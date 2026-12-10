#!/bin/bash
set -u

# Bluetooth MAC of the braille display. Set it in the environment, e.g.:
#   sudo BRAILLIANT_MAC=AA:BB:CC:DD:EE:FF ./brltty-bt-debug.sh
MAC="${BRAILLIANT_MAC:-}"
if [ -z "$MAC" ]; then
  echo "Set BRAILLIANT_MAC to your braille display's Bluetooth MAC address." >&2
  exit 1
fi
LOG=/tmp/brltty-bt-debug.log

systemctl stop brltty
sleep 1

timeout 20 brltty -b hw -d bluetooth:$MAC -l debug,usb,bt,hid,brldrv,gio -e -n >"$LOG" 2>&1
echo "brltty manual exit: $?"

echo "=== relevant lines ==="
grep -iE "humanware|brailliant|model|bluetooth|rfcomm|hidraw|device|error|open|connect" "$LOG" | tail -60

echo "=== full log saved to $LOG ==="

systemctl start brltty
sleep 2
echo "brltty service: $(systemctl is-active brltty)"
