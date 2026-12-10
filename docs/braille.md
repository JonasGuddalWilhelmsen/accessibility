# Braille setup (BRLTTY, Brailliant, xbrlapi)

This is the collected setup for a HumanWare Brailliant BRAILLE display used
over Bluetooth and USB with BRLTTY on GNOME/Fedora. The scripts live in
[`braille/`](../braille/) and are also installed to `~/.local/bin` by
`install.sh`. They write to `/etc`, so run them with `sudo`.

## Scripts

### `brltty-bt.sh` (Bluetooth)

Points `/etc/brltty.conf` at the display over Bluetooth and restarts BRLTTY.

```bash
sudo BRAILLIANT_MAC=AA:BB:CC:DD:EE:FF brltty-bt.sh
```

It backs up the old config to `/etc/brltty.conf.before-bt`, sets
`braille-device bluetooth:<MAC>`, then shows the BRLTTY status and log.

Pair the device first, for example with `bluetoothctl`:

```
power on
agent on
scan on
pair AA:BB:CC:DD:EE:FF
trust AA:BB:CC:DD:EE:FF
connect AA:BB:CC:DD:EE:FF
```

### `brltty-bt-debug.sh`

Runs BRLTTY manually for 20 seconds with verbose Bluetooth/HID logging and
prints the interesting lines. Full log: `/tmp/brltty-bt-debug.log`.

```bash
sudo BRAILLIANT_MAC=AA:BB:CC:DD:EE:FF brltty-bt-debug.sh
```

### `brltty-atspi.sh` (screen reader bridge)

Installs `brltty-at-spi2`, switches BRLTTY's `screen-driver` to `a2` so braille
follows Orca through AT-SPI, and gives the BRLTTY service access to the user
session D-Bus (a drop-in at
`/etc/systemd/system/brltty.service.d/session-bus.conf`). The runtime
directory is derived from the invoking user, so the script is not tied to a
particular UID.

```bash
sudo brltty-atspi.sh
```

### `brltty-revert.sh`

Undoes the AT-SPI setup: `screen-driver lx`, removes the D-Bus drop-in,
restarts BRLTTY. Useful when debugging without a screen reader running.

### `brltty-norwegian.sh` (Norwegian tables)

Sets Norwegian 8-dot computer braille and turns off contractions so BRLTTY
does not auto-select an English contraction table:

```
text-table no
contraction-table none
```

(A local custom table can be used instead with `text-table no-custom`; see
[`brltty.conf.example`](../braille/brltty.conf.example).)

### `fix-braille.sh` (USB HID problem)

Some Brailliant firmware stops exposing `hidraw` nodes after a udev rule
unbinds `usbhid`. This script disables the offending rule, re-enumerates the
HumanWare device (`1c71:c141`), checks for `hidraw` nodes, and restarts
BRLTTY. If BRLTTY still reports "descriptor not readable": power the display
off, unplug USB, wait 10 seconds, power on, replug, then
`sudo systemctl restart brltty`.

## xbrlapi and the GNOME consent dialog

Typing on the braille display goes through `xbrlapi` (Xwayland), which needs
GNOME Remote Desktop's "input events" portal permission. GNOME asks for
consent with a dialog every time it is needed, which makes braille typing
impractical. Two autostart entries in [`config/autostart/`](../config/autostart/)
fix this:

- `xbrlapi.desktop` starts `xbrlapi -q` at login.
- `portal-autoallow.desktop` starts `portal-autoallow.py`, a watcher that
  clicks **Allow** only on the Remote Desktop dialog (matched by the text
  "remote desktop" + "remote interaction"). Dialog text containing `usb`
  is deliberately ignored so other permission prompts are never touched.
  It logs to `~/.local/state/portal-autoallow.log`.

`portal-autoallow.py --dump` prints the dialog tree it can see, for
debugging when GNOME changes the dialog wording.

## Configuration reference

The target state of `/etc/brltty.conf` is documented in
[`braille/brltty.conf.example`](../braille/brltty.conf.example):

```
braille-driver hw
braille-device bluetooth:AA:BB:CC:DD:EE:FF
api-parameters Auth=keyfile:/etc/brlapi.key+polkit
contraction-table none
screen-driver lx
text-table no-custom
```

## Useful commands

```bash
systemctl status brltty                 # service state
journalctl -u brltty -n 50 --no-pager   # recent log
sudo systemctl restart brltty           # restart
ls -l /dev/hidraw*                      # USB HID nodes
grep -i BRLTTY /proc/bus/input/devices  # virtual keyboard present?
```
