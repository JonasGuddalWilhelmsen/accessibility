# Linux Accessibility Toolkit

A personal toolkit for a GNOME desktop used with a braille display and Orca:
BRLTTY helpers, a low-latency multi-voice Piper speech pipeline for Speech
Dispatcher, Orca extensions, AI text-to-speech for OpenCode and document
reading, and low-vision screen filters.

Built and tested on Fedora with GNOME, Orca, Speech Dispatcher, Piper, and a
HumanWare Brailliant BI over Bluetooth/USB. Most pieces are distro-agnostic;
a few notes below flag where things are Red Hat–family specific.

## What's inside

**Braille display support** — `braille/`,
[`docs/braille.md`](docs/braille.md)

- Helpers to bring a Brailliant up on BRLTTY: Bluetooth configuration and
  debugging, Norwegian 8-dot tables, an AT-SPI screen-reader bridge, a fix
  for the USB `hidraw` problem, a fix for the polkit authorization crash
  loop, and a restart-on-crash drop-in.
- [`bin/brltty-reconnect-watch.py`](bin/brltty-reconnect-watch.py): a
  user-session watchdog that restarts BRLTTY when the display reconnects, so
  braille typing recovers without a manual restart.
- [`braille/xbrlapi-shift-fix/`](braille/xbrlapi-shift-fix/): an
  `LD_PRELOAD` shim so shifted symbols (`%`, capital `A`) survive xbrlapi's
  XTest injection on Wayland, where `XkbLockModifiers` does not reach the
  injected key events.
- [`bin/portal-autoallow.py`](bin/portal-autoallow.py) +
  [`config/autostart/`](config/autostart/): auto-approve only the GNOME
  Remote Desktop input dialog so braille typing through `xbrlapi` does not
  require manual consent on every keystroke.

**Speech (local, low-latency)** — `bin/piper-fast-*`,
[`config/systemd/piper-fast.service`](config/systemd/piper-fast.service),
[`config/speech-dispatcher/`](config/speech-dispatcher/),
[`docs/speech-tts.md`](docs/speech-tts.md)

- A persistent Piper server keeping every voice model loaded, with a
  Speech Dispatcher client, so Orca voice switching is instant.
- Speech Dispatcher modules for English (Amy) and Norwegian (Talesyntese),
  a plain one-shot Piper pipeline, an RHVoice module profile, and tuned
  espeak-ng settings.

**Orca extensions** — [`orca/extensions/`](orca/extensions/),
[`docs/speech-tts.md`](docs/speech-tts.md)

- `opencode_duck.py` mutes Orca while other TTS is playing.
- An example Orca profile set: [`orca/orca-backup.ini`](orca/orca-backup.ini).

**AI TTS: OpenCode replies and documents** — [`opencode/`](opencode/),
[`docs/ai-tts.md`](docs/ai-tts.md)

- [`opencode/custom-tts.ts`](opencode/custom-tts.ts): speaks OpenCode
  replies aloud (Piper, local Zonos server, or Gemini TTS via OpenRouter).
- [`bin/read-doc`](bin/read-doc): read any document aloud (PDF, Office,
  Markdown, text) with Gemini TTS.
- [`bin/read-piper`](bin/read-piper): the same, fully local with Piper.
- [`bin/tts-kill`](bin/tts-kill): stop a running reading session, e.g. from a
  global shortcut; `tts kill` in the shell does the same.
- [`opencode/cli.json`](opencode/cli.json) and
  [`opencode/sounds/permission.wav`](opencode/sounds/permission.wav): OpenCode's
  own attention cues (permission prompt, finished reply), separate from the
  spoken replies.

**Low vision** — [`docs/screen-filters.md`](docs/screen-filters.md)

- [`bin/screen-red-dim`](bin/screen-red-dim),
  [`bin/screen-gamma-restore`](bin/screen-gamma-restore),
  [`bin/screen-gamma-capture`](bin/screen-gamma-capture): a red/dim filter
  through Mutter gamma ramps.
- [`bin/gnome-zoom.sh`](bin/gnome-zoom.sh): magnifier zoom step (±4x).

**Colorway: GNOME desktop and OpenCode** — [`config/gnome/`](config/gnome/),
[`opencode/themes/`](opencode/themes/), [`docs/colorway.md`](docs/colorway.md)

- Calm Teal: a low-glare, LHON-friendly dark suite — the `CalmTeal` GTK3
  theme derived from Adwaita (with Terminator tab/pane chrome), a Terminator
  palette, a Ptyxis palette, and the `calm-teal` OpenCode theme.
- Akko Fakko: GTK3 and GTK4/libadwaita user CSS that pins surfaces, selection
  pairs, the yellow focus ring, and status colours (ink surfaces, blue
  selection). It wins over the base theme for widget colours.
- Both palettes follow the same rules: no pure black or white, primary text
  at 7:1 or better, muted text at 4.5:1 or better, selection always sets
  foreground and background together, and status never relies on colour
  alone. [`config/gnome/check-contrast.py`](config/gnome/check-contrast.py)
  measures the shipped GTK4 CSS pairs.
- [`opencode/themes/`](opencode/themes/): the active `calm-teal.json` (V2
  schema) and the earlier `softdark.json` palette.

![A libadwaita window using the Akko Fakko colorway](docs/images/gnome-akko-fakko.png)

**AT-SPI utilities**

- [`bin/files-terminal`](bin/files-terminal): opens a terminal in the folder
  shown by the active Files (Nautilus) window, reading the breadcrumb over
  AT-SPI.

See [`docs/keybindings.md`](docs/keybindings.md) for the recommended GNOME
keyboard shortcuts that tie these together.

## Repository layout

```
bin/       command-line tools; install to ~/.local/bin
braille/   system-level BRLTTY helpers (need sudo); see docs/braille.md
config/    autostart entries, systemd unit, speech-dispatcher config,
           and config/gnome/ with the colorway (GTK CSS + theme, Terminator,
           Ptyxis)
orca/      Orca extensions and an example profile backup
opencode/  OpenCode TTS plugin and its config, plus themes/ with the
           OpenCode colorway
docs/      setup and background notes
```

## Install

User-level pieces (scripts, service, configs, extensions):

```bash
./install.sh            # keeps existing files that differ
./install.sh --force    # overwrite them
```

Then:

1. Download the Piper voices (see
   [docs/speech-tts.md](docs/speech-tts.md)).
2. Restart speech-dispatcher and Orca; log out and back in for the
   autostart entries.
3. Set up the keyboard shortcuts (see
   [docs/keybindings.md](docs/keybindings.md)).
4. Turn on the GNOME colorway: the files are installed, then set
   `color-scheme prefer-dark`, `gtk-theme CalmTeal`, and
   `accent-color blue` with `gsettings` (see
   [docs/colorway.md](docs/colorway.md)).
5. For the braille display, run the helpers in `braille/` (they edit
   `/etc`; see [docs/braille.md](docs/braille.md)).

Dependencies per component are listed in each doc. In short: Python 3 with
PyGObject, Speech Dispatcher, BRLTTY (+ `brltty-at-spi2` for AT-SPI),
Piper and its voices, PipeWire (`pw-play`), ALSA (`aplay`), espeak-ng,
pandoc, poppler-utils, and optionally LibreOffice for `.doc` files and
ffmpeg for speed changes.

## Sanitization

Everything private has been replaced before publishing:

- Home paths are `$HOME`, `~`, or systemd's `%h`; no usernames or UIDs.
- The braille display's Bluetooth MAC address is a placeholder; the scripts
  take it from `BRAILLIANT_MAC` in the environment.
- No API keys. `read-doc` and the OpenCode plugin read the OpenRouter key at
  runtime from `OPENROUTER_API_KEY` or the regular OpenCode `auth.json`
  (never committed).
- No personal documents, voice recordings, or account data.

## What is not included

- Voice models (`*.onnx`) and the Piper binary — download links are in
  [docs/speech-tts.md](docs/speech-tts.md).
- The RHVoice source tree (upstream clone, no local modifications).
- Personal OpenCode model-routing configuration.

## License

MIT — see [LICENSE](LICENSE). A few files carry their upstream notices:
`espeak-ng.conf` is adapted from espeak-ng (GPL-2.0-or-later), and the
`CalmTeal` GTK3 theme under `config/gnome/themes/` is generated from GTK's
Adwaita theme (LGPL-2.1-or-later).
