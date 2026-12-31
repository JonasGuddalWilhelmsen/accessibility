import { readFileSync, writeFileSync, appendFileSync, unlinkSync, copyFileSync, readdirSync, statSync } from "node:fs"
import { spawn } from "node:child_process"
import { connect } from "node:net"
import { homedir } from "node:os"
import { join } from "node:path"

const LOCK_FILE = "/tmp/opencode-tts.speaking"
const DEBUG_FILE = "/tmp/opencode-tts-debug.log"
const DEBUG = process.env.OPENCODE_TTS_DEBUG === "1"
const CONFIG_FILE = join(homedir(), ".config", "opencode", "opencode-tts.json")

const DEFAULT_CONFIG = {
  backend: "piper-server", // "piper-server" | "piper" | "zonos" | "openrouter"
  zonosUrl: "http://127.0.0.1:1919", // zonos3 ggml server
  zonosVoice: "default_34370fd91e3484ef", // Wyatt (American male)
  zonosSpeakingRate: 26, // model speaking-rate value (0 = model default)
  piperBin: join(homedir(), ".local", "bin", "piper"),
  piperEn: join(homedir(), ".local", "share", "piper-voices", "en_US-amy-medium.onnx"),
  piperNo: join(homedir(), ".local", "share", "piper-voices", "no_NO-talesyntese-medium.onnx"),
  piperLengthScale: 0.6, // lower = faster
  piperServerSock: `/tmp/piper-fast-${process.getuid?.() ?? 1000}.sock`,
  piperServerDir: `/tmp/piper-fast-${process.getuid?.() ?? 1000}`,
  piperServerEn: "amy17", // voice name in the persistent piper server (0.6 length_scale)
  piperServerNo: "norwegian17",
  voice: "Leda", // openrouter voice
  model: "google/gemini-3.8-flash-lite-tts", // openrouter model
  speed: 1.0, // ffmpeg atempo (1 = off)
  volume: 1.1, // pw-play playback volume (file backends only)
}

const NO_WORDS = new Set([
  "og", "ikke", "jeg", "det", "er", "til", "på", "som", "med", "for", "av", "en", "et", "den", "de",
  "har", "kan", "vi", "du", "meg", "deg", "han", "hun", "denne", "dette", "at", "så", "men", "om",
  "fra", "vil", "bare", "opp", "ned", "ut", "inn", "blir", "ble", "være", "hvordan", "hva", "hvor",
  "når", "hvorfor", "takk", "hei", "ja", "nei", "noe", "noen", "også", "etter", "over", "under",
  "må", "skal", "kunne", "gjøre", "gjør", "fordi", "veldig", "litt", "her", "der", "sin", "sine",
])

// Events that mark the end of an assistant reply. This build emits
// `session.execution.succeeded` (the `session.idle` name is not emitted).
const DONE_EVENTS = new Set(["session.execution.succeeded", "session.idle"])

function writeLog(args: unknown[]) {
  try {
    appendFileSync(DEBUG_FILE, `${new Date().toISOString()} ${args.map((a) => (typeof a === "string" ? a : JSON.stringify(a))).join(" ")}\n`)
  } catch {}
}

/** Always-on, low-volume lifecycle/error logging (silence debugging). */
function logAlways(...args: unknown[]) {
  writeLog(args)
}

function log(...args: unknown[]) {
  if (!DEBUG) return
  writeLog(args)
}

function loadConfig(): typeof DEFAULT_CONFIG {
  try {
    return { ...DEFAULT_CONFIG, ...JSON.parse(readFileSync(CONFIG_FILE, "utf8")) }
  } catch {
    return { ...DEFAULT_CONFIG }
  }
}

/** Turn Markdown into plain prose so symbols aren't spoken aloud. */
export function cleanForSpeech(md: string): string {
  let t = md
  // fenced code blocks
  t = t.replace(/```[\s\S]*?```/g, " Code block omitted. ")
  // inline code -> its content
  t = t.replace(/`([^`]+)`/g, "$1")
  // images -> alt text, links -> text
  t = t.replace(/!\[([^\]]*)\]\([^)]*\)/g, "$1")
  t = t.replace(/\[([^\]]+)\]\([^)]*\)/g, "$1")
  // bold / italic markers (repeat for nesting)
  for (let i = 0; i < 2; i++) {
    t = t.replace(/(\*\*\*|\*\*|__)(.+?)\1/g, "$2")
    t = t.replace(/(\*|_)([^*_\n]+?)\1/g, "$2")
  }
  // headings, blockquotes, list markers, horizontal rules
  t = t.replace(/^\s{0,3}#{1,6}\s+/gm, "")
  t = t.replace(/^\s{0,3}>\s?/gm, "")
  t = t.replace(/^\s*[-*+]\s+/gm, "")
  t = t.replace(/^\s*\d+[.)]\s+/gm, "")
  t = t.replace(/^\s*([-*_])\1{2,}\s*$/gm, "")
  // table separator rows and pipes
  t = t.replace(/^\s*\|?[\s:|-]+\|[\s:|-]*$/gm, "")
  t = t.replace(/\|/g, ", ")
  // html tags
  t = t.replace(/<[^>]+>/g, " ")
  // common symbols / typography
  t = t.replace(/→|->|=>/g, " to ")
  t = t.replace(/[–—]/g, ", ")
  t = t.replace(/[×✕]/g, " times ")
  t = t.replace(/[✅❌⭐✨🔥👍🎉]/g, " ")
  t = t.replace(/[•·▪◦]/g, " ")
  t = t.replace(/&amp;/g, " and ").replace(/&/g, " and ")
  // any stray markdown punctuation
  t = t.replace(/[*_`#>~^]/g, " ")
  // collapse whitespace
  t = t.replace(/[ \t]{2,}/g, " ").replace(/ +\n/g, "\n").replace(/\n{3,}/g, "\n\n").trim()
  return t
}

function detectLang(text: string): "no" | "en" {
  if (/[æøå]/i.test(text)) return "no"
  const words = text.toLowerCase().match(/[a-zæøå]+/g) ?? []
  if (!words.length) return "en"
  let hits = 0
  for (const w of words) if (NO_WORDS.has(w)) hits++
  return hits / words.length >= 0.12 ? "no" : "en"
}

function splitSentences(text: string): string[] {
  return (text.match(/[^.!?…]+[.!?…]+[\s]*|[^.!?…]+$/g) ?? [text]).map((s) => s.trim()).filter(Boolean)
}

function wrapLong(sentence: string, max: number): string[] {
  const out: string[] = []
  let rest = sentence
  while (rest.length > max) {
    let cut = rest.lastIndexOf(" ", max)
    if (cut <= 0) cut = max
    out.push(rest.slice(0, cut).trim())
    rest = rest.slice(cut).trim()
  }
  if (rest) out.push(rest)
  return out
}

/** Split text into language-homogeneous chunks, preferring sentence boundaries. */
function chunkText(text: string): { text: string; lang: "no" | "en" }[] {
  const chunks: { text: string; lang: "no" | "en" }[] = []
  for (const para of text.split(/\n+/)) {
    const t = para.trim()
    if (!t) continue
    for (const sentence of splitSentences(t)) {
      for (const piece of wrapLong(sentence, 240)) {
        const lang = detectLang(piece)
        const last = chunks[chunks.length - 1]
        if (last && last.lang === lang && last.text.length + piece.length + 1 <= 280) {
          last.text = `${last.text} ${piece}`
        } else {
          chunks.push({ text: piece, lang })
        }
      }
    }
  }
  return chunks
}

const OPENROUTER_AUTH = () => join(homedir(), ".local", "share", "opencode", "auth.json")

function getOpenRouterKey(): string | undefined {
  if (process.env.OPENROUTER_API_KEY) return process.env.OPENROUTER_API_KEY
  try {
    const auth = JSON.parse(readFileSync(OPENROUTER_AUTH(), "utf8"))
    return auth?.openrouter?.key ?? auth?.openrouter?.apiKey ?? auth?.openrouter?.access
  } catch {
    return undefined
  }
}

/** Spawn a command and resolve with its exit code (null if it could not start). */
function run(cmd: string, args: string[]): Promise<number | null> {
  return new Promise((resolve) => {
    try {
      const child = spawn(cmd, args, { stdio: "ignore" })
      child.on("error", () => resolve(null))
      child.on("close", (code) => resolve(code))
    } catch {
      resolve(null)
    }
  })
}

/** Run Piper: text on stdin, WAV to a file. Resolves true on success. */
function piperSynth(cfg: typeof DEFAULT_CONFIG, model: string, text: string, out: string): Promise<boolean> {
  return new Promise((resolve) => {
    try {
      const args = ["--model", model, "--output_file", out, "--length_scale", String(cfg.piperLengthScale), "--sentence_silence", "0.1", "--quiet"]
      const child = spawn(cfg.piperBin, args, { stdio: ["pipe", "ignore", "ignore"] })
      child.on("error", () => resolve(false))
      child.on("close", (code) => resolve(code === 0))
      child.stdin.write(`${text}\n`)
      child.stdin.end()
    } catch {
      resolve(false)
    }
  })
}

/** Copy the most recent WAV produced by the piper server for a voice (used for repeat). */
function copyNewestWav(cfg: typeof DEFAULT_CONFIG, voice: string, dest: string) {
  try {
    const dir = join(cfg.piperServerDir, voice)
    const files = readdirSync(dir).filter((f) => f.endsWith(".wav"))
    if (!files.length) {
      log("copyNewestWav: no wavs in", dir)
      return
    }
    let newest = ""
    let newestMs = -1
    for (const f of files) {
      const p = join(dir, f)
      let st
      try {
        st = statSync(p)
      } catch {
        continue
      }
      if (st.size <= 44) continue // skip empty / header-only placeholders
      if (st.mtimeMs > newestMs) {
        newestMs = st.mtimeMs
        newest = p
      }
    }
    if (!newest) {
      log("copyNewestWav: no non-empty wavs in", dir)
      return
    }
    log("copyNewestWav:", newest, "size", newestMs >= 0 ? statSync(newest).size : -1, "->", dest)
    copyFileSync(newest, dest)
  } catch (err) {
    log("copyNewestWav error:", String(err))
  }
}

/** Speak via the persistent piper server socket. Resolves when playback finishes. */
function speakViaServer(cfg: typeof DEFAULT_CONFIG, voice: string, text: string, destForRepeat: string): Promise<boolean> {
  return new Promise((resolve) => {
    let settled = false
    let sock: any
    const finish = (ok: boolean) => {
      if (settled) return
      settled = true
      try {
        sock?.destroy()
      } catch {}
      if (ok) copyNewestWav(cfg, voice, destForRepeat)
      resolve(ok)
    }
    try {
      sock = connect(cfg.piperServerSock)
    } catch {
      return resolve(false)
    }
    let buf = ""
    sock.setTimeout(30000, () => finish(false))
    sock.on("connect", () => sock.write(`${voice}\t${text}\n`))
    sock.on("data", (d: Buffer) => {
      buf += d.toString()
      if (buf.includes("OK")) finish(true)
    })
    sock.on("error", () => finish(false))
    sock.on("close", () => finish(false))
  })
}

export default {
  id: "custom-tts",
  setup(ctx: any) {
    // Only one plugin instance may speak, and it must be a *live* one.
    // Hot-reloads and extra locations can leave several instances subscribed;
    // without a guard they each play the same reply. A single "newest id"
    // global is not enough: when that instance is disposed (its location is
    // evicted, or it is hot-reloaded away) the id is left dangling and every
    // surviving instance stays muted forever. Track the live instances instead
    // and let the newest live one speak; disposing it promotes the next one.
    const instanceId = `${Date.now()}-${Math.random().toString(36).slice(2)}`
    const registry = ((globalThis as any).__ocTtsRegistry ??= []) as { id: string; live: boolean }[]
    for (let i = registry.length - 1; i >= 0; i--) if (!registry[i]?.live) registry.splice(i, 1)
    const me = { id: instanceId, live: true }
    registry.push(me)
    const isCurrent = () => {
      for (let i = registry.length - 1; i >= 0; i--) if (registry[i]?.live) return registry[i].id === instanceId
      return false
    }
    logAlways("setup invoked", instanceId)
    const controller = new AbortController()
    let generation = 0
    let lastSpokenID = ""

    const synthOpenRouter = async (cfg: typeof DEFAULT_CONFIG, text: string, outFast: string): Promise<string | null> => {
      const apiKey = getOpenRouterKey()
      if (!apiKey) {
        logAlways("openrouter: no API key found")
        return null
      }
      for (let attempt = 0; attempt < 2; attempt++) {
        try {
          const res = await fetch("https://openrouter.ai/api/v1/audio/speech", {
            method: "POST",
            headers: { Authorization: `Bearer ${apiKey}`, "Content-Type": "application/json" },
            body: JSON.stringify({ model: cfg.model, voice: cfg.voice, input: text, response_format: "wav" }),
          })
          if (!res.ok) {
            logAlways("openrouter HTTP", res.status, (await res.text()).slice(0, 300))
            continue
          }
          const raw = outFast.replace("-fast.wav", ".wav")
          writeFileSync(raw, Buffer.from(await res.arrayBuffer()))
          if (cfg.speed !== 1) {
            await run("ffmpeg", ["-y", "-loglevel", "error", "-i", raw, "-filter:a", `atempo=${cfg.speed}`, outFast])
            return outFast
          }
          return raw
        } catch (err) {
          logAlways("openrouter synth error:", String(err))
        }
      }
      return null
    }

    const synthZonos = async (cfg: typeof DEFAULT_CONFIG, text: string, lang: "no" | "en", outFast: string): Promise<string | null> => {
      const raw = outFast.replace("-fast.wav", ".wav")
      try {
        const payload: any = {
          text,
          language: lang === "no" ? "no" : "en_us",
          speaker_embedding_id: cfg.zonosVoice,
          speaker_mode: "embedding",
          stream: false,
          format: "wav",
        }
        if (cfg.zonosSpeakingRate) payload.condition_values = { speaking_rate: cfg.zonosSpeakingRate }
        const res = await fetch(`${cfg.zonosUrl}/v2/generate`, {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify(payload),
        })
        if (!res.ok) {
          log("zonos error:", res.status, (await res.text()).slice(0, 200))
          return null
        }
        writeFileSync(raw, Buffer.from(await res.arrayBuffer()))
        if (cfg.speed !== 1) {
          await run("ffmpeg", ["-y", "-loglevel", "error", "-i", raw, "-filter:a", `atempo=${cfg.speed}`, outFast])
          return outFast
        }
        return raw
      } catch (err) {
        log("zonos synth error:", String(err))
        return null
      }
    }

    const synthPiper = async (cfg: typeof DEFAULT_CONFIG, text: string, lang: "no" | "en", outFast: string): Promise<string | null> => {
      const raw = outFast.replace("-fast.wav", ".wav")
      const model = lang === "no" ? cfg.piperNo : cfg.piperEn
      const ok = await piperSynth(cfg, model, text, raw)
      if (!ok) return null
      if (cfg.speed !== 1) {
        await run("ffmpeg", ["-y", "-loglevel", "error", "-i", raw, "-filter:a", `atempo=${cfg.speed}`, outFast])
        return outFast
      }
      return raw
    }

    void (async () => {
      // Reconnect forever: if the event stream ever ends or throws (which is
      // what silently killed speech before), resubscribe instead of going
      // permanently deaf until a manual reload.
      while (!controller.signal.aborted) {
        try {
          logAlways("subscribing to event stream")
          for await (const event of ctx.event.subscribe({ signal: controller.signal })) {
          if (!DONE_EVENTS.has(event?.type)) continue
          if (!isCurrent()) continue

          const sessionID = event?.data?.sessionID ?? event?.properties?.sessionID
          if (!sessionID) continue

          try {
            const cfg = loadConfig()
            const res: any = await ctx.session.context({ sessionID })
            const messages: any[] = Array.isArray(res) ? res : (res?.data ?? [])
            const lastAssistant = [...messages].reverse().find((m: any) => (m?.type ?? m?.info?.role) === "assistant")
            const parts: any[] = lastAssistant?.content ?? lastAssistant?.parts ?? []
            const text = parts
              .filter((p: any) => p?.type === "text")
              .map((p: any) => p.text)
              .join("\n")
              .trim()

            if (!text) continue
            const id = lastAssistant?.id ?? ""
            if (id && id === lastSpokenID) continue
            lastSpokenID = id

            const cleanText = cleanForSpeech(text)
            if (!cleanText) continue
            const myGen = ++generation
            await run("pkill", ["-f", "pw-play.*opencode-tts"])
            await run("bash", ["-c", "rm -f /tmp/opencode-tts-last-*.wav"])

            const chunks = chunkText(cleanText)
            logAlways(`trigger session=${sessionID} backend=${cfg.backend} chars=${text.length}->${cleanText.length} chunks=${chunks.length}`)

            const prepare = async (i: number): Promise<string | null> => {
              const outFast = `/tmp/opencode-tts-${i}-fast.wav`
              if (cfg.backend === "zonos") return synthZonos(cfg, chunks[i].text, chunks[i].lang, outFast)
              if (cfg.backend === "piper") return synthPiper(cfg, chunks[i].text, chunks[i].lang, outFast)
              return synthOpenRouter(cfg, chunks[i].text, outFast)
            }

            writeFileSync(LOCK_FILE, "1")
            try {
              if (cfg.backend === "piper-server") {
                for (let i = 0; i < chunks.length; i++) {
                  if (myGen !== generation) return
                  const voice = chunks[i].lang === "no" ? cfg.piperServerNo : cfg.piperServerEn
                  await speakViaServer(cfg, voice, chunks[i].text, `/tmp/opencode-tts-last-${i}.wav`)
                  if (myGen !== generation) return
                }
              } else {
                let next: Promise<string | null> = prepare(0)
                for (let i = 0; i < chunks.length; i++) {
                  const file = await next
                  if (myGen !== generation) return
                  if (i + 1 < chunks.length) next = prepare(i + 1)
                  if (!file) continue
                  const last = `/tmp/opencode-tts-last-${i}.wav`
                  try {
                    copyFileSync(file, last)
                  } catch {}
                  await run("pw-play", ["--volume", String(cfg.volume), last])
                  if (myGen !== generation) return
                }
              }
            } finally {
              if (myGen === generation) {
                try {
                  unlinkSync(LOCK_FILE)
                } catch {}
              }
            }
          } catch (err) {
            log("handler error:", String(err))
            try {
              unlinkSync(LOCK_FILE)
            } catch {}
          }
        }
        } catch (err) {
          logAlways("subscription ended:", String(err))
        }
        if (controller.signal.aborted) break
        await new Promise((resolve) => setTimeout(resolve, 2000))
      }
      logAlways("custom-tts loop stopped")
    })()

    return () => {
      const wasCurrent = isCurrent()
      controller.abort()
      me.live = false
      const idx = registry.indexOf(me)
      if (idx >= 0) registry.splice(idx, 1)
      if (wasCurrent) {
        try {
          unlinkSync(LOCK_FILE)
        } catch {}
        void run("pkill", ["-f", "pw-play.*opencode-tts"])
      }
      logAlways("disposed", instanceId)
    }
  },
}
