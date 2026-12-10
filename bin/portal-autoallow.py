#!/usr/bin/env python3
# Auto-approve only the GNOME "An application wants to capture input events"
# (Remote Desktop) portal dialog. Scoped by dialog text so USB and screen-share
# permission prompts are never touched.

import os
import sys
import time

import pyatspi

LOG = os.path.expanduser("~/.local/state/portal-autoallow.log")

REQUIRED_MARKERS = (
    "remote desktop",
    "remote interaction",
)

ALLOW_LABELS = {
    "allow",
    "share",
    "accept",
    "tillat",
    "godta",
    "del",
}

SKIP_LABELS = {
    "deny",
    "cancel",
    "avsla",
    "avslå",
    "avbryt",
}

TARGET_APPS = (
    "xdg-desktop-portal-gnome",
    "gnome-shell",
)


def log(message):
    try:
        with open(LOG, "a", encoding="utf-8") as stream:
            stream.write(time.strftime("%Y-%m-%d %H:%M:%S ") + message + "\n")
    except Exception:
        pass


def walk(node, depth=0):
    if depth > 60:
        return
    yield node
    try:
        count = node.childCount
    except Exception:
        return
    for index in range(count):
        try:
            child = node.getChildAtIndex(index)
        except Exception:
            continue
        if child is None:
            continue
        yield from walk(child, depth + 1)


def node_text(node):
    parts = []
    try:
        if node.name:
            parts.append(node.name)
    except Exception:
        pass
    try:
        text = node.queryText()
        if text is not None:
            value = text.getText(0, -1)
            if value:
                parts.append(value)
    except Exception:
        pass
    return parts


def subtree_text(node):
    parts = []
    for item in walk(node):
        parts.extend(node_text(item))
    return " ".join(parts)


def label_of(node):
    try:
        return (node.name or "").replace("_", "").strip().lower()
    except Exception:
        return ""


def press(node):
    try:
        action = node.queryAction()
        if action is not None:
            for index in range(action.nActions):
                try:
                    if action.doAction(index):
                        return True
                except Exception:
                    continue
    except Exception:
        pass
    try:
        if node.doAction(0):
            return True
    except Exception:
        pass
    return False


def ensure_remote_interaction_on(dialog):
    for item in walk(dialog):
        try:
            if item.getRoleName() != "switch":
                continue
        except Exception:
            continue
        if "remote interaction" not in (item.name or "").lower():
            continue
        try:
            if item.queryAction().nActions < 1:
                continue
        except Exception:
            continue
        try:
            if item.getState().contains(pyatspi.STATE_CHECKED):
                return True
        except Exception:
            pass
        try:
            if item.queryAction().doAction(0):
                log("enabled 'Allow Remote Interaction' switch")
                return True
        except Exception:
            pass
    return False


def click_allow(dialog):
    buttons = []
    for item in walk(dialog):
        try:
            if item.getRoleName() in ("push button", "button"):
                buttons.append(item)
        except Exception:
            continue

    for button in buttons:
        if label_of(button) in ALLOW_LABELS:
            if press(button):
                return label_of(button)

    for button in buttons:
        label = label_of(button)
        if label and label not in SKIP_LABELS:
            if press(button):
                return label

    return None


def scan():
    try:
        desktop = pyatspi.Registry.getDesktop(0)
    except Exception:
        return False

    for application in desktop:
        try:
            app_name = application.name or ""
        except Exception:
            continue
        if app_name not in TARGET_APPS:
            continue

        for node in walk(application):
            try:
                role = node.getRoleName()
            except Exception:
                continue
            if role not in ("dialog", "alert", "frame", "window"):
                continue

            text = subtree_text(node).lower()
            if not all(marker in text for marker in REQUIRED_MARKERS):
                continue
            if "usb" in text:
                continue

            ensure_remote_interaction_on(node)
            pressed = click_allow(node)
            if pressed:
                log("approved RemoteDesktop dialog (app=%s, button=%s)" % (app_name, pressed))
                return True

    return False


def main():
    if "--dump" in sys.argv:
        try:
            desktop = pyatspi.Registry.getDesktop(0)
        except Exception as error:
            print("desktop error: %r" % (error,))
            return
        for application in desktop:
            try:
                if (application.name or "") not in TARGET_APPS:
                    continue
            except Exception:
                continue
            print("APP:", application.name)
            for node in walk(application):
                try:
                    role = node.getRoleName()
                except Exception:
                    continue
                if role in ("dialog", "alert", "frame", "window", "label", "push button", "check box", "toggle button"):
                    try:
                        name = node.name
                    except Exception:
                        name = "?"
                    print("  " * 0, role, "|", repr(name))
        return

    log("watcher started (pid %d)" % os.getpid())
    while True:
        try:
            if scan():
                time.sleep(1.0)
        except Exception as error:
            log("error: %r" % (error,))
        time.sleep(0.4)


if __name__ == "__main__":
    main()
