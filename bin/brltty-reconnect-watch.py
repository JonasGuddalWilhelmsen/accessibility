#!/usr/bin/env python3
"""Restart BRLTTY and xbrlapi when the braille display reconnects.

On this machine the Perkins keystroke path is

    braille keys -> brltty -> BrlAPI -> xbrlapi -> Xwayland (XTest) -> app

When the Bluetooth display drops and comes back, brltty re-initialises the
display *output* (you can read braille again) but the keystroke path does not
always recover, and because brltty keeps running the packaged
``Restart=on-failure`` drop-in never fires. The result is the familiar
"reconnected but not typing" state, which a manual ``systemctl restart
brltty`` clears.

This watcher runs in the user session. It watches /sys/class/hidraw for the
display (re)appearing and then restarts brltty, and brings xbrlapi back.

Restarting brltty needs root, so the watcher calls ``sudo -n systemctl restart
brltty``; install the matching passwordless rule once with
``braille/brltty-reconnect-allow.sh`` (run via sudo).

Usage:
    brltty-reconnect-watch.py            run in the foreground (autostart does this)
    brltty-reconnect-watch.py --probe    print what the watcher can see now
    brltty-reconnect-watch.py --once      restart once and exit (for testing)

Logs to ~/.local/state/brltty-reconnect-watch.log.
"""

import os
import subprocess
import sys
import time

HID_DIR = "/sys/class/hidraw"

# Substring matched (case-insensitively) against the HID_NAME of each hidraw
# device. Override with BRAILLIANT_HID_NAME="Martin Mimi" for a different
# display.
MATCH = os.environ.get("BRAILLIANT_HID_NAME", "Brailliant")

# How often to poll sysfs, and how long to wait for re-enumeration to settle
# before restarting (a reconnect briefly produces several hidraw nodes).
POLL_SECONDS = float(os.environ.get("BRAILLIANT_POLL_SECONDS", "2"))
SETTLE_SECONDS = float(os.environ.get("BRAILLIANT_SETTLE_SECONDS", "4"))

# Minimum seconds between two automatic restarts, to survive a flapping link.
MIN_INTERVAL_SECONDS = float(os.environ.get("BRAILLIANT_MIN_INTERVAL_SECONDS", "15"))

RESTART_XBRLAPI = os.environ.get("BRAILLIANT_RESTART_XBRLAPI", "1").lower() not in (
    "0",
    "no",
    "false",
    "off",
)

SHIM = os.path.expanduser("~/.local/lib/brltty/libxkb_shift_fix.so")
LOG = os.path.expanduser("~/.local/state/brltty-reconnect-watch.log")

_last_restart = 0.0


def log(message):
    line = time.strftime("%Y-%m-%d %H:%M:%S ") + message + "\n"
    try:
        with open(LOG, "a", encoding="utf-8") as stream:
            stream.write(line)
    except OSError:
        pass


def _read_hid_name(node):
    try:
        with open(os.path.join(node, "device", "uevent"), encoding="utf-8", errors="replace") as stream:
            for line in stream:
                if line.startswith("HID_NAME="):
                    return line[len("HID_NAME="):].strip()
    except OSError:
        pass
    return ""


def snapshot():
    """Return {hidraw-name: realpath} for every matching display interface."""
    devices = {}
    try:
        entries = sorted(os.listdir(HID_DIR))
    except OSError:
        return devices
    for name in entries:
        if not name.startswith("hidraw"):
            continue
        node = os.path.join(HID_DIR, name)
        if MATCH.lower() in _read_hid_name(node).lower():
            devices[name] = os.path.realpath(node)
    return devices


def run(argv):
    try:
        proc = subprocess.run(
            argv,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
            timeout=30,
        )
        return proc.returncode, proc.stdout or ""
    except Exception as error:  # noqa: BLE001 - report anything as a failure
        return 1, repr(error)


def restart_xbrlapi():
    # xbrlapi reconnects to BrlAPI on its own after brltty restarts, but a
    # fresh copy clears a session that has wedged.
    run(["pkill", "-x", "xbrlapi"])
    time.sleep(1)
    env = os.environ.copy()
    if os.path.exists(SHIM):
        env["LD_PRELOAD"] = SHIM + ((":" + env["LD_PRELOAD"]) if env.get("LD_PRELOAD") else "")
    try:
        subprocess.Popen(
            ["xbrlapi", "-q"],
            env=env,
            start_new_session=True,
            stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        log("xbrlapi restarted")
    except OSError as error:
        log("could not start xbrlapi: %r" % (error,))


def recover(reason):
    global _last_restart

    now = time.monotonic()
    if now - _last_restart < MIN_INTERVAL_SECONDS:
        log("skipping restart (%s): only %.0fs since the last one" % (reason, now - _last_restart))
        return
    if not snapshot():
        log("skipping restart (%s): display is not present" % reason)
        return

    _last_restart = now
    log("restarting brltty (%s)" % reason)
    code, output = run(["sudo", "-n", "systemctl", "restart", "brltty"])
    if code != 0:
        log("brltty restart failed (rc=%d): %s" % (code, output.strip()))
        log("hint: install the passwordless rule with: sudo braille/brltty-reconnect-allow.sh")
        return

    time.sleep(2)
    if RESTART_XBRLAPI:
        restart_xbrlapi()
    log("recovery done")


def probe():
    found = snapshot()
    if not found:
        print("no display matching %r present" % MATCH)
    for name, path in sorted(found.items()):
        print("%s -> %s" % (name, path))


def main():
    os.makedirs(os.path.dirname(LOG), exist_ok=True)

    if "--probe" in sys.argv:
        probe()
        return
    if "--once" in sys.argv:
        recover("manual --once")
        return

    log("watcher started (pid %d), match=%r" % (os.getpid(), MATCH))
    previous = snapshot()
    if previous:
        log("display already present: %s" % ", ".join(sorted(previous)))

    pending_until = None
    while True:
        try:
            current = snapshot()
            if current != previous:
                if current:
                    verb = "re-enumerated" if previous else "appeared"
                    log("display %s: %s" % (verb, ", ".join(sorted(current))))
                    pending_until = time.monotonic() + SETTLE_SECONDS
                else:
                    log("display disappeared")
                    pending_until = None
                previous = current

            if pending_until is not None and time.monotonic() >= pending_until:
                pending_until = None
                recover("display reappeared")
        except Exception as error:  # noqa: BLE001 - never die on a transient error
            log("error: %r" % (error,))
        time.sleep(POLL_SECONDS)


if __name__ == "__main__":
    main()
