#!/usr/bin/env bash
# Install the user-level pieces of this toolkit into $HOME.
#
#   ./install.sh            install, skipping files that already exist
#   ./install.sh --force    overwrite existing files
#
# System-level braille setup (BRLTTY, /etc/brltty.conf, udev) is not touched
# here; see docs/braille.md and the scripts in braille/.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FORCE=0

for arg in "$@"; do
  case "$arg" in
    --force) FORCE=1 ;;
    -h|--help)
      echo "usage: $0 [--force]"
      exit 0
      ;;
    *)
      echo "unknown option: $arg" >&2
      exit 1
      ;;
  esac
done

installed=0
skipped=0

install_file() {
  local src="$1" dst="$2" mode="${3:-0644}"
  mkdir -p "$(dirname "$dst")"
  if [ -e "$dst" ]; then
    if cmp -s "$src" "$dst"; then
      echo "  = $dst (up to date)"
      installed=$((installed + 1))
      return
    fi
    if [ "$FORCE" -ne 1 ]; then
      echo "  ! $dst differs; keeping it (use --force to overwrite)"
      skipped=$((skipped + 1))
      return
    fi
  fi
  install -m "$mode" "$src" "$dst"
  echo "  + $dst"
  installed=$((installed + 1))
}

install_tree() {
  local src="$1" dst="$2" mode="${3:-0644}"
  local added=0 same=0 kept=0 rel f
  while IFS= read -r -d '' f; do
    rel="${f#"$src"/}"
    if [ -e "$dst/$rel" ]; then
      if cmp -s "$f" "$dst/$rel"; then
        same=$((same + 1))
        continue
      fi
      if [ "$FORCE" -ne 1 ]; then
        echo "  ! $dst/$rel differs; keeping it (use --force to overwrite)"
        kept=$((kept + 1))
        continue
      fi
    fi
    install -D -m "$mode" "$f" "$dst/$rel"
    added=$((added + 1))
  done < <(find "$src" -type f -print0)
  echo "  + $dst ($added installed/updated, $same up to date, $kept kept)"
  installed=$((installed + added + same))
  skipped=$((skipped + kept))
}

echo "==> command-line tools -> ~/.local/bin"
for f in "$ROOT"/bin/*; do
  [ -f "$f" ] || continue
  install_file "$f" "$HOME/.local/bin/$(basename "$f")" 0755
done

echo "==> braille helpers -> ~/.local/bin"
for f in "$ROOT"/braille/*.sh; do
  install_file "$f" "$HOME/.local/bin/$(basename "$f")" 0755
done

echo "==> xbrlapi Shift fix (Xwayland)"
if command -v gcc >/dev/null 2>&1; then
  "$ROOT/braille/xbrlapi-shift-fix/build.sh" || \
    echo "  ! could not build the Shift fix; xbrlapi still works without it"
else
  echo "  ! gcc not found; skipping the Shift fix build (see docs/braille.md)"
fi

echo "==> systemd user service"
install_file "$ROOT/config/systemd/piper-fast.service" \
  "$HOME/.config/systemd/user/piper-fast.service"
if command -v systemctl >/dev/null 2>&1; then
  systemctl --user daemon-reload || true
  systemctl --user enable piper-fast.service || true
  echo "  (start it with: systemctl --user start piper-fast)"
fi

echo "==> desktop autostart"
for f in "$ROOT"/config/autostart/*.desktop; do
  install_file "$f" "$HOME/.config/autostart/$(basename "$f")"
done

echo "==> speech-dispatcher"
install_file "$ROOT/config/speech-dispatcher/speechd.conf" \
  "$HOME/.config/speech-dispatcher/speechd.conf"
for f in "$ROOT"/config/speech-dispatcher/modules/*.conf; do
  install_file "$f" "$HOME/.config/speech-dispatcher/modules/$(basename "$f")"
done

echo "==> Orca extensions"
for f in "$ROOT"/orca/extensions/*.py; do
  install_file "$f" "$HOME/.local/share/orca/extensions/$(basename "$f")"
done

echo "==> OpenCode TTS plugin"
install_file "$ROOT/opencode/custom-tts.ts" \
  "$HOME/.config/opencode/plugin/custom-tts.ts"
install_file "$ROOT/opencode/opencode-tts.json" \
  "$HOME/.config/opencode/opencode-tts.json"

echo "==> OpenCode CLI settings (theme + attention sounds)"
install_file "$ROOT/opencode/cli.json" \
  "$HOME/.config/opencode/cli.json"
install_file "$ROOT/opencode/sounds/permission.wav" \
  "$HOME/.config/opencode/sounds/permission.wav"

echo "==> OpenCode themes"
for f in "$ROOT"/opencode/themes/*.json; do
  install_file "$f" "$HOME/.config/opencode/themes/$(basename "$f")"
done

echo "==> GNOME colorway"
install_file "$ROOT/config/gnome/gtk-4.0/gtk.css" \
  "$HOME/.config/gtk-4.0/gtk.css"
install_file "$ROOT/config/gnome/gtk-4.0/gtk.css" \
  "$HOME/.config/gtk-4.0/gtk-dark.css"
install_file "$ROOT/config/gnome/gtk-3.0/gtk.css" \
  "$HOME/.config/gtk-3.0/gtk.css"
install_file "$ROOT/config/gnome/gtk-3.0/gtk.css" \
  "$HOME/.config/gtk-3.0/gtk-dark.css"
install_tree "$ROOT/config/gnome/themes/CalmTeal" \
  "$HOME/.local/share/themes/CalmTeal"
install_file "$ROOT/config/gnome/terminator/config" \
  "$HOME/.config/terminator/config"
install_file "$ROOT/config/gnome/ptyxis/Calm Teal.palette" \
  "$HOME/.local/share/org.gnome.Ptyxis/palettes/Calm Teal.palette"

printf 'Installed: %d file(s), skipped: %d.\n' "$installed" "$skipped"

cat <<'EOF'

Next steps:
  1. Download the Piper voice models (see docs/speech-tts.md).
  2. Restart speech-dispatcher and Orca; log out and back in for the
     autostart entries.
  3. Set up the GNOME keyboard shortcuts (see docs/keybindings.md).
  4. Turn on the GNOME colorway (see docs/colorway.md):
       gsettings set org.gnome.desktop.interface color-scheme prefer-dark
       gsettings set org.gnome.desktop.interface gtk-theme CalmTeal
       gsettings set org.gnome.desktop.interface accent-color blue
     then restart apps or log out and back in. Pick the Calm Teal palette
     for the default profile in Ptyxis.
  5. Set up the braille display if you have not already (see
     docs/braille.md; the braille/ scripts need sudo).
EOF
