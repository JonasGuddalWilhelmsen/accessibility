# Screen filters and magnifier

Light-sensitivity helpers built on GNOME's Mutter DisplayConfig D-Bus API
(CRTC gamma ramps) plus a magnifier zoom step for the GNOME magnifier.

## Red filter and dim

Three scripts in [`bin/`](../bin/):

- [`screen-gamma-capture`](../bin/screen-gamma-capture) — saves the current
  gamma ramps of the first active CRTC to
  `~/.local/share/screen-state/gamma-original.json` (or a path given as the
  first argument). Run it once while the screen is in its normal state.
- [`screen-red-dim`](../bin/screen-red-dim) — applies a filter that keeps
  80% of the red channel, cuts green to 10%, and removes blue
  (a red/dim "night" mode). It re-finds the active CRTC by the connector name
  saved at capture time, so it works across restarts.
- [`screen-gamma-restore`](../bin/screen-gamma-restore) — restores the saved
  ramps.

```bash
screen-gamma-capture   # once, when the screen looks normal
screen-red-dim         # apply
screen-gamma-restore   # undo
```

Notes:

- The filter is a gamma ramp, not a compositor overlay: it resets on logout,
  reboot, resolution changes, or any monitor change. Re-apply (or re-capture
  after switching monitors) as needed.
- These require a GNOME/Mutter session; there is a companion note kept in
  the original setup under `Documents/scripts/screen-commands.md`.

## Magnifier zoom step

[`bin/gnome-zoom.sh`](../bin/gnome-zoom.sh) adjusts the GNOME magnifier zoom
by 4x per run (range 1–16) and enables the magnifier if it is off:

```bash
gnome-zoom.sh in    # zoom in
gnome-zoom.sh out   # zoom out
```

It reads and writes the `org.gnome.desktop.a11y.magnifier` /
`org.gnome.desktop.a11y.applications` GSettings. The recommended bindings
(Ctrl+Alt+Up / Ctrl+Alt+Down) are in [keybindings.md](keybindings.md);
they are the same commands.
