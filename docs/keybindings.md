# Keyboard shortcuts

The accessibility-relevant GNOME custom shortcuts. Paths assume the scripts
are installed in `~/.local/bin` (see `install.sh`).

| Shortcut | Name | Command |
|---|---|---|
| Ctrl+Alt+Up | Zoom In | `~/.local/bin/gnome-zoom.sh in` |
| Ctrl+Alt+Down | Zoom Out | `~/.local/bin/gnome-zoom.sh out` |
| Super+Insert | Repeat OpenCode TTS | `~/.local/bin/opencode-tts-repeat` |
| Super+Alt+Return | Terminal in Files folder | `~/.local/bin/files-terminal` |

`files-terminal` is an AT-SPI utility: it reads the location breadcrumb from
the active Files (Nautilus) window and opens a terminal in that folder; it
does nothing when Files is not focused.

## Recreating them with gsettings

```bash
MEDIA=org.gnome.settings-daemon.plugins.media-keys

bind() {  # bind <slug> "<name>" "<command>" "<binding>"
  local path="/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/$1/"
  gsettings set org.gnome.settings-daemon.plugins.media-keys.custom-keybinding:$path name "$2"
  gsettings set org.gnome.settings-daemon.plugins.media-keys.custom-keybinding:$path command "$3"
  gsettings set org.gnome.settings-daemon.plugins.media-keys.custom-keybinding:$path binding "$4"
}

bind custom-zoom-in "Zoom In" \
  "$HOME/.local/bin/gnome-zoom.sh in" "<Control><Alt>Up"
bind custom-zoom-out "Zoom Out" \
  "$HOME/.local/bin/gnome-zoom.sh out" "<Control><Alt>Down"
bind custom-tts-repeat "Repeat OpenCode TTS" \
  "$HOME/.local/bin/opencode-tts-repeat" "<Super>Insert"
bind custom-term-in-files "Terminal in Files folder" \
  "$HOME/.local/bin/files-terminal" "<Super><Alt>Return"

# Register the new entries (extend the list if you already have custom ones).
gsettings set $MEDIA custom-keybindings "['/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom-zoom-in/', '/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom-zoom-out/', '/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom-tts-repeat/', '/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom-term-in-files/']"
```

The same dialog is available in GNOME Settings under Keyboard > Custom
Shortcuts ("View and Customize Shortcuts" > "Custom Shortcuts").

## Orca keybinding

The `orca_repeat` extension adds **Orca modifier + Left arrow** (Insert +
Left on a laptop layout) to repeat the most recent utterance. See
[speech-tts.md](speech-tts.md).
