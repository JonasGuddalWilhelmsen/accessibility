#!/bin/bash
set -u
CONF=/etc/brltty.conf

cp -a "$CONF" "$CONF.before-norwegian" 2>/dev/null || true

# Norwegian 8-dot computer braille text table
if grep -q '^text-table' "$CONF"; then
  sed -i 's|^text-table.*|text-table no|' "$CONF"
else
  echo 'text-table no' >> "$CONF"
fi

# Disable contraction so it does not autoselect English (en_US)
if grep -q '^contraction-table' "$CONF"; then
  sed -i 's|^contraction-table.*|contraction-table none|' "$CONF"
else
  echo 'contraction-table none' >> "$CONF"
fi

echo "--- config now ---"
grep -vE '^\s*#|^\s*$' "$CONF"

systemctl restart brltty
sleep 3

echo "--- status ---"
systemctl is-active brltty

echo "--- log ---"
journalctl -u brltty -n 8 --no-pager
