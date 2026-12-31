#!/usr/bin/env python3
"""Measure the colour pairs used by the Akko Fakko GTK user CSS.

  python3 config/gnome/check-contrast.py

Reads the colours out of gtk-4.0/gtk.css and checks every pair the stylesheet
actually uses. Editing a colour without its partner fails here instead of on
the screen. Selection is checked as a pair on purpose: a background without
its matching foreground is what leaves dark text on a dark selected row.

Adapted from the Akko Fakko macro tracker's tools/gnome_theme.py.
"""

import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
CSS = os.path.join(HERE, "gtk-4.0", "gtk.css")

# (foreground, background, minimum, what it is)
PAIRS = [
    ("window-fg-color", "window-bg-color", 7.0, "text on the window"),
    ("view-fg-color", "view-bg-color", 7.0, "text in a view"),
    ("headerbar-fg-color", "headerbar-bg-color", 7.0, "text on the headerbar"),
    ("sidebar-fg-color", "sidebar-bg-color", 7.0, "text in the sidebar"),
    ("card-fg-color", "card-bg-color", 7.0, "text on a card"),
    ("dialog-fg-color", "dialog-bg-color", 7.0, "text in a dialog"),
    ("popover-fg-color", "popover-bg-color", 7.0, "text in a popover"),
    ("akko-selected-fg", "akko-selected-bg", 7.0, "off-white on the selection fill"),
    ("akko-selected-edge", "window-bg-color", 3.0, "the edge that makes a selection a shape"),
    ("akko-selected-edge", "view-bg-color", 3.0, "the edge on a view"),
    ("akko-action-fg", "akko-action-bg", 4.5, "label on the yellow action"),
    ("akko-destructive-fg", "akko-destructive-bg", 4.5, "label on a destructive action"),
    ("accent-color", "window-bg-color", 4.5, "links and accent text on the window"),
    ("accent-color", "card-bg-color", 4.5, "accent text on a card"),
    ("success-fg-color", "success-bg-color", 4.5, "label on a success fill"),
    ("warning-fg-color", "warning-bg-color", 4.5, "label on a warning fill"),
    ("error-fg-color", "error-bg-color", 4.5, "label on an error fill"),
    ("akko-focus", "window-bg-color", 3.0, "focus ring on the window"),
    ("akko-focus", "card-bg-color", 3.0, "focus ring on a card"),
    ("akko-border", "card-bg-color", 3.0, "borders on a card"),
    ("akko-border", "window-bg-color", 3.0, "borders on the window"),
]


def hex_rgb(value):
    m = re.match(r"#([0-9a-fA-F]{6})$", value.strip())
    if not m:
        return None
    v = int(m.group(1), 16)
    return ((v >> 16) & 255, (v >> 8) & 255, v & 255)


def luminance(rgb):
    out = []
    for c in rgb:
        s = c / 255
        out.append(s / 12.92 if s <= 0.04045 else ((s + 0.055) / 1.055) ** 2.4)
    return 0.2126 * out[0] + 0.7152 * out[1] + 0.0722 * out[2]


def ratio(a, b):
    la, lb = luminance(a), luminance(b)
    hi, lo = max(la, lb), min(la, lb)
    return (hi + 0.05) / (lo + 0.05)


def colours(css):
    out = {}
    for name, value in re.findall(r"@define-color\s+([a-z0-9_-]+)\s+(#[0-9a-fA-F]{6})", css):
        out[name] = hex_rgb(value)
    for name, value in re.findall(r"--([a-z0-9-]+):\s*(#[0-9a-fA-F]{6})", css):
        out[name] = hex_rgb(value)
    return out


def main():
    with open(CSS) as f:
        tokens = colours(f.read())
    failed = 0
    print("Akko Fakko GTK theme — contrast")
    for fg, bg, minimum, what in PAIRS:
        if fg not in tokens or bg not in tokens:
            print("  ??   %-34s %s or %s is not defined" % (what, fg, bg))
            failed += 1
            continue
        r = ratio(tokens[fg], tokens[bg])
        mark = "ok  " if r >= minimum else "FAIL"
        if r < minimum:
            failed += 1
        print("  %s %6.2f:1  (min %.1f)  %s" % (mark, r, minimum, what))
    if failed:
        print("\n%d problem(s)" % failed)
        return 1
    print("\nall pairs pass")
    return 0


if __name__ == "__main__":
    sys.exit(main())
