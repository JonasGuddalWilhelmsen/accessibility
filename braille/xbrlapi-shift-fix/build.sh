#!/usr/bin/env bash
# Build the xbrlapi Shift shim (LD_PRELOAD) used on Wayland.
#
#   ./build.sh                       build into ~/.local/lib/brltty/
#   XKB_SHIFT_FIX_DIR=/path ./build.sh
#
# See docs/braille.md for what the shim does and why it is needed.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
src="$here/xkb_shift_fix.c"
out_dir="${XKB_SHIFT_FIX_DIR:-$HOME/.local/lib/brltty}"
out="$out_dir/libxkb_shift_fix.so"

if ! command -v gcc >/dev/null 2>&1; then
  echo "gcc not found; install a C compiler to build the Shift fix" >&2
  exit 1
fi

# Link against the runtime X libraries directly, so the -devel packages
# (libX11.so / libXtst.so linker names) are not required.
lib_path() {
  ldconfig -p 2>/dev/null | awk -v name="$1" '$1 == name { print $NF; exit }'
}

x11="$(lib_path libX11.so.6)"
xtst="$(lib_path libXtst.so.6)"

if [ -z "$x11" ] || [ -z "$xtst" ]; then
  echo "libX11.so.6 or libXtst.so.6 not found; install the X11 runtime libraries" >&2
  exit 1
fi

mkdir -p "$out_dir"
gcc -shared -fPIC -O2 -Wall -o "$out" "$src" -ldl "$x11" "$xtst"
echo "built $out"
