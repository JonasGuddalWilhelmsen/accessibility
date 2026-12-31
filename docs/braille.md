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

### `brltty-fix-auth.sh` (polkit crash loop)

Rewrites `/etc/brltty.conf` so BrlAPI uses only the keyfile authorization
scheme, dropping the `+polkit` fallback:

```
api-parameters Auth=keyfile:/etc/brlapi.key+polkit   # before
api-parameters Auth=keyfile:/etc/brlapi.key          # after
```

On Fedora with SELinux enforcing, the polkit path crashes BRLTTY: the BrlAPI
server asks polkit whether each connecting client (Orca, `xbrlapi`) may use
the braille device, SELinux denies `brltty_t` the lookup of the client's
`/proc` entry, polkit replies `Process not found`, and BRLTTY retries about
once a second until it aborts with `SIGTRAP` (a core dump in
`polkit_authority_check_authorization_sync`, leaving the display dead).
Keyfile-only authorization skips polkit entirely — the `brlapi` group already
has read access to `/etc/brlapi.key`. The script backs up the config to
`/etc/brltty.conf.before-authfix` and restarts BRLTTY.

```bash
sudo brltty-fix-auth.sh
```

### `brltty-autorestart.sh` (restart after a crash)

The packaged BRLTTY unit is `Restart=no`, so a crash leaves the display dead
until it is restarted by hand. This installs a drop-in,
`/etc/systemd/system/brltty.service.d/restart.conf`, with `Restart=on-failure`,
reloads systemd and restarts BRLTTY.

```bash
sudo brltty-autorestart.sh
```

### `brltty-reconnect-watch.py` (reconnect watchdog)

The keystroke path is brltty → BrlAPI → xbrlapi → Xwayland, separate from the
display output. When the Bluetooth display drops and comes back, brltty
re-initialises the display output but the keystroke path does not always
recover — and because brltty never *crashes*, the `Restart=on-failure` drop-in
above never fires, so the display looks connected but nothing types until
brltty is restarted by hand.

`bin/brltty-reconnect-watch.py` runs in the user session (autostarted like
`portal-autoallow.py`). It polls `/sys/class/hidraw` for the display
reappearing, then restarts brltty and bounces xbrlapi. Restarting brltty needs
root, so install the passwordless rule once:

```bash
sudo brltty-reconnect-allow.sh
```

That writes `/etc/sudoers.d/brltty-reconnect`, scoped to restarting brltty
only (`systemctl restart brltty` or `try-restart`). The watcher logs to
`~/.local/state/brltty-reconnect-watch.log`; run it with `--probe` to print
what it can see and `--once` to restart immediately (for testing). Point it at
a different display with `BRAILLIANT_HID_NAME`, or skip the xbrlapi bounce with
`BRAILLIANT_RESTART_XBRLAPI=0`.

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

## Shifted symbols on Wayland (xbrlapi Shift fix)

On a Wayland session, `xbrlapi` injects braille input into Xwayland with
XTest, but applies modifiers such as Shift with `XkbLockModifiers()`. Xwayland
(under Mutter) does not include that locked modifier in the state of the
injected key event, so shifted characters arrive wrong: dots 4‑6 (`%`) becomes
`5`, and dots 1‑7 (capital `A`) becomes `a`. BRLTTY itself sends the correct
characters; the loss happens in xbrlapi's injection.

`braille/xbrlapi-shift-fix/` is a small `LD_PRELOAD` shim that replaces
`XkbLockModifiers()` in xbrlapi with real modifier key presses, which Xwayland
does forward correctly. Build it with:

```bash
braille/xbrlapi-shift-fix/build.sh   # builds ~/.local/lib/brltty/libxkb_shift_fix.so
```

and start xbrlapi through the wrapper that loads it:

```bash
xbrlapi-shift-fix.sh -q
```

`config/autostart/xbrlapi.desktop` already uses the wrapper, so a fresh login
picks it up automatically, and `install.sh` builds the shim. The wrapper falls
back to a plain `xbrlapi` when the shim has not been built, so nothing breaks
without it. Set `XKB_SHIFT_FIX_DEBUG=1` in xbrlapi's environment to log every
`XkbLockModifiers` call to `/tmp/xbrlapi-shift-fix.log`.

How this was pinned down, in case it recurs:

- A BrlAPI capture client at priority 100 (higher than xbrlapi/Orca) shows
  BRLTTY emitting `SYM 0x25` (`%`) and `SYM 0x41` (`A`), so the tables are
  fine.
- In a Wayland-native GTK entry, a locked Shift produced `5`, while a real
  Shift key press produced `%`.

## Configuration reference

The target state of `/etc/brltty.conf` is documented in
[`braille/brltty.conf.example`](../braille/brltty.conf.example):

```
braille-driver hw
braille-device bluetooth:AA:BB:CC:DD:EE:FF
api-parameters Auth=keyfile:/etc/brlapi.key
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
