# Speech: Speech Dispatcher + fast Piper voices + Orca

Orca talks to Speech Dispatcher, which runs one of the modules in
[`config/speech-dispatcher/`](../config/speech-dispatcher/). The interesting
part is the **piper-fast** pair: a persistent Piper server that keeps every
voice model loaded in memory, so switching voices in Orca never pays the
~1.5–2 s model-reload cost.

```
Orca -> Speech Dispatcher -> piper-fast-client -> Unix socket
     -> piper-fast-server (one Piper process per voice) -> aplay -> speakers
```

## The piper-fast server

Files: [`bin/piper-fast-server`](../bin/piper-fast-server),
[`bin/piper-fast-client`](../bin/piper-fast-client),
[`config/systemd/piper-fast.service`](../config/systemd/piper-fast.service).

The server listens on `/tmp/piper-fast-<uid>.sock`, keeps a Piper process per
voice, and plays audio itself. Protocol: the client sends one line
`<voice>\t<text>\n`; the server replies `OK\n` when playback has finished. If
the client disconnects early (Orca interrupts), playback stops.

Voices are defined in the `VOICES` table at the top of `piper-fast-server`:

| Name | Model | `length_scale` | Used by |
|---|---|---|---|
| `amy` | `en_US-amy-medium` | 0.32 | Orca English profile (fast) |
| `norwegian` | `no_NO-talesyntese-medium` | 0.32 | Orca Norwegian profile (fast) |
| `amy17` | `en_US-amy-medium` | 0.6 | OpenCode TTS plugin |
| `norwegian17` | `no_NO-talesyntese-medium` | 0.6 | OpenCode TTS plugin |

Lower `length_scale` is faster. The server strips non-speakable symbol
characters (the same filter as [`bin/tts-filter`](../bin/tts-filter)) so
things like "black square" are not announced.

### Installation

1. Get the Piper binary (for example from the
   [piper releases](https://github.com/rhasspy/piper/releases)) and place it
   at `~/.local/bin/piper`. This path is expected by `piper-fast-server`,
   `read-piper`, and `piper.conf`.
2. Download two voice models (`.onnx` plus `.onnx.json`) into
   `~/.local/share/piper-voices/`:

   ```bash
   mkdir -p ~/.local/share/piper-voices
   cd ~/.local/share/piper-voices
   base=https://huggingface.co/rhasspy/piper-voices/resolve/main
   curl -LO $base/en/en_US/amy/medium/en_US-amy-medium.onnx
   curl -LO $base/en/en_US/amy/medium/en_US-amy-medium.onnx.json
   curl -LO $base/no/no_NO/talesyntese/medium/no_NO-talesyntese-medium.onnx
   curl -LO $base/no/no_NO/talesyntese/medium/no_NO-talesyntese-medium.onnx.json
   ```

3. Install and enable the service (done automatically by `install.sh`):

   ```bash
   systemctl --user daemon-reload
   systemctl --user enable --now piper-fast.service
   ```

4. To test without a screen reader:

   ```bash
   ~/.local/bin/piper-fast-client amy "Hello from Piper"
   ~/.local/bin/piper-fast-client norwegian "Hei fra Piper"
   ```

The client also starts the server itself if the systemd unit is not running,
so the service is a convenience rather than a hard requirement.
`PIPER_FAST_DEBUG=1` logs activity to stderr.

## Speech Dispatcher modules

[`config/speech-dispatcher/`](../config/speech-dispatcher/) contains
`speechd.conf` and the module configs:

- `piper-amy.conf` — English (Amy) through `piper-fast-client amy`.
  Default module (`DefaultModule piper-amy`).
- `piper-norwegian.conf` — Norwegian (Talesyntese) through the server.
- `piper.conf` — plain (non-persistent) Piper pipeline: text is piped
  straight through the `piper` binary into `aplay`.
- `rhvoice.conf` — experimental RHVoice module profile.
- `espeak-ng.conf` — espeak-ng tweaks (raised maximum rate, no capital
  pitch rise) kept as a fallback voice.

Installation is a straight copy: `speechd.conf` to
`~/.config/speech-dispatcher/` and the modules to
`~/.config/speech-dispatcher/modules/`. `speechd.conf` uses `$HOME` for the
client path, which works because generic modules execute their command
through a shell. Restart Speech Dispatcher afterwards
(`systemctl --user restart speech-dispatcher`, or just log out and back in).

In Orca's speech settings, choose Speech Dispatcher ("Spiel" here) and the
Piper synthesizers; an example profile set (English, Norwegian, a typing
profile) is kept in [`orca/orca-backup.ini`](../orca/orca-backup.ini).

## Orca extensions

[`orca/extensions/`](../orca/extensions/) holds two small Orca extensions.
Copy them to `~/.local/share/orca/extensions/` and enable them in Orca's
Preferences (Extensions tab).

- `opencode_duck.py` — mutes Orca while the file
  `/tmp/opencode-tts.speaking` exists, so other TTS playback (OpenCode
  replies, `read-doc`, `read-piper`) is never talked over. It polls every
  150 ms and only unmutes what it muted itself.
- `orca_repeat.py` — adds a command (Orca modifier + Left arrow, Insert +
  Left by default) that repeats the most recent utterance. Chunks spoken
  within 0.9 s are treated as one utterance to avoid repeating single
  characters.
