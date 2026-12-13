#!/bin/sh
# Start xbrlapi with the XkbLockModifiers -> XTest modifier shim.
#
# On Wayland, xbrlapi injects braille input into Xwayland with XTest, but
# applies modifiers such as Shift with XkbLockModifiers(), which Xwayland does
# not reflect in injected key events. Shifted characters then arrive wrong
# ('%' as '5', capital 'A' as 'a'). The shim turns those locked modifiers into
# real modifier key presses. See docs/braille.md.
#
# The shim is optional: if it has not been built, this falls back to a plain
# xbrlapi, so nothing breaks.
#
# Usage: xbrlapi-shift-fix.sh [xbrlapi options...]
set -eu

shim="${XKB_SHIFT_FIX_SO:-$HOME/.local/lib/brltty/libxkb_shift_fix.so}"

if [ -r "$shim" ]; then
  LD_PRELOAD="$shim${LD_PRELOAD:+:$LD_PRELOAD}"
  export LD_PRELOAD
fi

exec xbrlapi "$@"
