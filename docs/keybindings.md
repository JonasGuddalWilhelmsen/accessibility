# Keyboard shortcuts

The accessibility-relevant GNOME custom shortcuts. Paths assume the scripts
are installed in `~/.local/bin` (see `install.sh`).

| Shortcut | Name | Command |
|---|---|---|
| Ctrl+Alt+Up | Zoom In | `~/.local/bin/gnome-zoom.sh in` |
| Ctrl+Alt+Down | Zoom Out | `~/.local/bin/gnome-zoom.sh out` |
| Super+Alt+Return | Terminal in Files folder | `~/.local/bin/files-terminal` |

`files-terminal` is an AT-SPI utility: it reads the location breadcrumb from
the active Files (Nautilus) window and opens a terminal in that folder; it
does nothing when Files is not focused.

## Stopping TTS reading

Bind `~/.local/bin/tts-kill` to a shortcut so `tts`/`read-doc`/`read-piper`
can be stopped from any window. Ctrl+Alt+S pairs with the Ctrl+Alt+R
"Repeat OpenCode TTS" shortcut (using the `bind` helper below):

```bash
bind custom-tts-kill "Stop TTS Reading" \
  "$HOME/.local/bin/tts-kill" "<Control><Alt>s"
```

Add the new path to the `custom-keybindings` list as shown in the next section.
See [ai-tts.md](ai-tts.md#stopping-playback) for what the command stops.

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
bind custom-term-in-files "Terminal in Files folder" \
  "$HOME/.local/bin/files-terminal" "<Super><Alt>Return"

# Register the new entries (extend the list if you already have custom ones).
gsettings set $MEDIA custom-keybindings "['/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom-zoom-in/', '/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom-zoom-out/', '/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom-term-in-files/']"
```

The same dialog is available in GNOME Settings under Keyboard > Custom
Shortcuts ("View and Customize Shortcuts" > "Custom Shortcuts").
