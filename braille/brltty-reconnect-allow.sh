#!/bin/bash
set -u

# Let the invoking user restart BRLTTY without a password, so the user-session
# watcher (brltty-reconnect-watch.py) can rebuild the keystroke path after the
# braille display reconnects. Scoped to exactly this one command.
#
# Run with sudo.

SUDOERS=/etc/sudoers.d/brltty-reconnect
TARGET_USER="${SUDO_USER:-${USER:-$(id -un)}}"

if [ "$TARGET_USER" = "root" ]; then
  echo "Run this with sudo from your normal account, or set SUDO_USER." >&2
  exit 1
fi

cat >"$SUDOERS" <<EOF
# Installed by brltty-reconnect-allow.sh. Lets the user-session braille
# watcher restart BRLTTY after the display reconnects (see docs/braille.md).
$TARGET_USER ALL=(root) NOPASSWD: /usr/bin/systemctl restart brltty, /usr/bin/systemctl try-restart brltty
EOF

chmod 0440 "$SUDOERS"

if ! visudo -cf "$SUDOERS"; then
  echo "invalid sudoers file; removing it" >&2
  rm -f "$SUDOERS"
  exit 1
fi

echo "wrote $SUDOERS:"
cat "$SUDOERS"
echo
echo "Check it with:  sudo -u $TARGET_USER sudo -n systemctl restart brltty"
