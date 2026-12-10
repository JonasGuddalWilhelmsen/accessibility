#!/bin/bash
set -u

rule=/etc/udev/rules.d/99-brltty-brailliant.rules
disabled=/etc/udev/rules.d/99-brltty-brailliant.rules.disabled

echo "1) Disabling the rule that unbinds usbhid (brltty needs hidraw)..."
if [ -e "$rule" ]; then
  mv -v "$rule" "$disabled"
else
  echo "   already disabled or absent"
fi

echo "2) Reloading udev rules..."
udevadm control --reload-rules

echo "3) Stopping brltty..."
systemctl stop brltty

echo "4) Re-enumerating the Brailliant USB device..."
for d in /sys/bus/usb/devices/*; do
  [ -r "$d/idVendor" ] || continue
  [ "$(cat "$d/idVendor" 2>/dev/null)" = "1c71" ] || continue
  [ "$(cat "$d/idProduct" 2>/dev/null)" = "c141" ] || continue
  base=$(basename "$d")
  echo "   resetting $base"
  echo 0 > "$d/authorized" 2>/dev/null || true
  sleep 2
  echo 1 > "$d/authorized" 2>/dev/null || true
done

echo "5) Waiting for hidraw nodes..."
sleep 3
ls -l /dev/hidraw* 2>/dev/null
echo "   Look for hidraw7 and hidraw8 in the list above."
dmesg 2>/dev/null | grep -iE "1C71|brailliant" | tail -4

echo "6) Starting brltty..."
systemctl start brltty
sleep 4

echo "7) Status:"
systemctl --no-pager --full status brltty 2>/dev/null | head -12
echo "---- recent brltty log ----"
journalctl -u brltty -n 25 --no-pager
echo "---- done ----"
echo "If brltty still repeats 'descriptor not readable', fully power OFF the"
echo "Brailliant, unplug USB, wait 10 seconds, power on, replug, then run:"
echo "   sudo systemctl restart brltty"
