#!/bin/bash
set -u
CONF=/etc/brltty.conf

if grep -q '^screen-driver' "$CONF"; then
  sed -i 's|^screen-driver.*|screen-driver lx|' "$CONF"
else
  echo 'screen-driver lx' >> "$CONF"
fi

rm -f /etc/systemd/system/brltty.service.d/session-bus.conf
systemctl daemon-reload
systemctl restart brltty
sleep 4

echo "--- config ---"
grep -vE '^\s*#|^\s*$' "$CONF"
echo "--- status ---"
systemctl is-active brltty
echo "--- log ---"
journalctl -u brltty -n 15 --no-pager
