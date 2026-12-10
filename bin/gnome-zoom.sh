#!/usr/bin/env bash
set -euo pipefail

dir="${1:-in}"
schema="org.gnome.desktop.a11y.magnifier"
apps="org.gnome.desktop.a11y.applications"
step="4.0"
min="1.0"
max="16.0"

cur=$(gsettings get "$schema" mag-factor)
new=$(awk -v c="$cur" -v d="$dir" -v s="$step" -v lo="$min" -v hi="$max" 'BEGIN {
  v = (d == "in") ? c + s : c - s;
  if (v < lo) v = lo;
  if (v > hi) v = hi;
  printf "%.2f", v;
}')

gsettings set "$apps" screen-magnifier-enabled true
gsettings set "$schema" mag-factor "$new"
