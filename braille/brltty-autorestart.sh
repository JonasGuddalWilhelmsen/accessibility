#!/bin/bash
set -u

# Install a systemd drop-in so BRLTTY is restarted automatically if it ever
# crashes. The packaged unit is Restart=no, so a crash otherwise leaves the
# braille display dead until it is restarted by hand.
#
# Run with sudo.

DROPIN_DIR=/etc/systemd/system/brltty.service.d
DROPIN="$DROPIN_DIR/restart.conf"

mkdir -p "$DROPIN_DIR"
cat >"$DROPIN" <<'EOF'
# Restart BRLTTY if it crashes (the packaged unit has Restart=no).
[Service]
Restart=on-failure
RestartSec=2
EOF

echo "wrote $DROPIN:"
cat "$DROPIN"

systemctl daemon-reload
systemctl restart brltty
sleep 3

echo "--- status ---"
systemctl is-active brltty
systemctl show brltty -p Restart -p RestartUSec --no-pager
