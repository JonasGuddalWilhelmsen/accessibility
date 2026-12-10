# AI-assisted TTS: OpenCode replies and document reading

Three tools read text aloud through AI-ish pipelines and share the same
"duck Orca while playing" mechanism (the `/tmp/opencode-tts.speaking` lock
file watched by the `opencode_duck` Orca extension).

## OpenCode TTS plugin

Files: [`opencode/custom-tts.ts`](../opencode/custom-tts.ts),
[`opencode/opencode-tts.json`](../opencode/opencode-tts.json).

An OpenCode plugin that speaks every assistant reply aloud. Copy
`custom-tts.ts` to `~/.config/opencode/plugin/` and
`opencode-tts.json` to `~/.config/opencode/`, then restart OpenCode.

How it works:

1. Subscribes to the OpenCode event stream
   (`session.execution.succeeded`, with `session.idle` as a fallback) and
   reconnects forever if the stream drops.
2. Takes the last assistant message, converts Markdown to plain prose
   (code blocks are replaced with "Code block omitted", links/images become
   their text, symbols are expanded or dropped).
3. Splits the text into sentence-boundary chunks and detects each chunk's
   language (Norwegian vs. English) so mixed-language replies are spoken with
   the right voice.
4. Plays chunk by chunk with look-ahead, writing each chunk to
   `/tmp/opencode-tts-last-<n>.wav` so it can be repeated later.

Playback backends (`backend` in `opencode-tts.json`):

| Backend | What it does |
|---|---|
| `piper-server` (default) | Sends chunks to the persistent [`piper-fast` server](speech-tts.md) using the `amy17`/`norwegian17` voices |
| `piper` | Runs the `piper` binary per chunk with `piperLengthScale` |
| `zonos` | Local Zonos GGML server (`zonosUrl`, default `http://127.0.0.1:1919`) with a saved speaker embedding |
| `openrouter` | Gemini TTS via the OpenRouter API (`model`, `voice`) |

Config keys: `backend`, `voice`, `model`, `speed` (ffmpeg `atempo` for the
file backends), `volume` (`pw-play`). The OpenRouter key is read from
`OPENROUTER_API_KEY` or the regular OpenCode `auth.json`; no key is stored in
this repository.

Debugging: `OPENCODE_TTS_DEBUG=1` writes to `/tmp/opencode-tts-debug.log`.

### Repeating the last reply

[`bin/opencode-tts-repeat`](../bin/opencode-tts-repeat) stops any current
playback and replays the `/tmp/opencode-tts-last-*.wav` files in order at the
volume from `opencode-tts.json`. It is bound to Super+Insert in
[the keybindings](keybindings.md).

## Reading documents aloud

### `read-doc` (Gemini TTS via OpenRouter)

[`bin/read-doc`](../bin/read-doc) opens a document in its viewer and speaks
it. Text is extracted per page/section (PDF via `pdftotext`, Office and HTML
via `pandoc`/`soffice`), links and URLs are stripped, and chunks are
synthesized with one-chunk look-ahead.

```bash
read-doc ~/Documents/report.pdf
```

Controls (single keypress on the controlling terminal):

- during playback: `q` quit, `s` skip to the next page/section
- at a page break: Return next, `b` back, `r` repeat, `q` quit

Key/voice config: `OPENROUTER_API_KEY` (falls back to the OpenCode
`auth.json`), `READ_DOC_VOICE`, `READ_DOC_MODEL`, `READ_DOC_VOLUME`,
`READ_DOC_LOCK`.

### `read-piper` (fully local)

[`bin/read-piper`](../bin/read-piper) has the same interface but synthesizes
locally with one persistent Piper process — no API key, no network:

```bash
read-piper en ~/Documents/report.pdf   # English (Amy)
read-piper no ~/Documents/rapport.pdf  # Norwegian (Talesyntese)
read-piper en --rate 0.5 --volume 0.8 file.pdf
```

It reuses the extraction machinery of `read-doc` (loaded from
`~/.local/bin/read-doc`), so both must be installed side by side. `--dry-run`
prints the extraction and chunk plan without playing audio.

## The `tts` shell function

The `.bashrc` snippet that ties it together:

```bash
# Read a document aloud with AI TTS while opening it in a viewer:
#   tts example.pdf          -> OpenRouter Gemini TTS (read-doc)
#   tts piper example.pdf    -> local Piper (read-piper)
tts() {
    case "${1:-}" in
        piper)
            shift
            read-piper "$@"
            ;;
        *)
            read-doc "$@"
            ;;
    esac
}
```

## Requirements

- `read-doc`: `pdftotext` (poppler-utils), `pandoc`, `soffice` (LibreOffice,
  optional), `pw-play`, an OpenRouter API key.
- `read-piper`: the `piper` binary and voice models (see
  [speech-tts.md](speech-tts.md)).
- plugin: OpenCode with a configured OpenRouter provider for the
  `openrouter`/Gemini backends; `piper-server` works fully offline.
