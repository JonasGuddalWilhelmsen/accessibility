#!/bin/bash
set -u

# Bluetooth MAC of the braille display. Set it in the environment, e.g.:
#   sudo BRAILLIANT_MAC=AA:BB:CC:DD:EE:FF ./brltty-bt.sh
MAC="${BRAILLIANT_MAC:-}"
if [ -z "$MAC" ]; then
  echo "Set BRAILLIANT_MAC to your braille display's Bluetooth MAC address." >&2
  exit 1
fi

cp -a /etc/brltty.conf /etc/brltty.conf.before-bt 2>/dev/null || true

if grep -q '^braille-device' /etc/brltty.conf; then
  sed -i "s|^braille-device.*|braille-device bluetooth:$MAC|" /etc/brltty.conf
else
  echo "braille-device bluetooth:$MAC" >> /etc/brltty.conf
fi

echo "--- brltty.conf now ---"
grep -nE '^braille-(driver|device)' /etc/brltty.conf

systemctl restart brltty
sleep 6

echo "--- status ---"
systemctl is-active brltty

echo "--- brltty log (last 30) ---"
journalctl -u brltty -n 30 --no-pager

echo "--- model detection / errors ---"
journalctl -u brltty --no-pager -n 200 2>/dev/null | grep -iE "detected Humanware|Model Name|braille input|HID|error|Bluetooth" | tail -20

echo "--- brltty virtual keyboard present? ---"
grep -i 'BRLTTY.*Keyboard' /proc/bus/input/devices || echo "(no brltty keyboard yet)"
