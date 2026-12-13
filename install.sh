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

echo "==> command-line tools -> ~/.local/bin"
for f in "$ROOT"/bin/*; do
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

printf 'Installed: %d file(s), skipped: %d.\n' "$installed" "$skipped"

cat <<'EOF'

Next steps:
  1. Download the Piper voice models (see docs/speech-tts.md).
  2. Restart speech-dispatcher and Orca; log out and back in for the
     autostart entries.
  3. Set up the GNOME keyboard shortcuts (see docs/keybindings.md).
  4. Set up the braille display if you have not already (see
     docs/braille.md; the braille/ scripts need sudo).
EOF
