#!/bin/bash
set -u

# Make BrlAPI use only the keyfile authorization scheme, dropping the
# '+polkit' fallback that crashes BRLTTY on Fedora/SELinux.
#
# With 'Auth=keyfile:/etc/brlapi.key+polkit' the BrlAPI server asks polkit
# whether each connecting client (Orca, xbrlapi) may use the braille device.
# SELinux denies brltty_t the lookup of the client's /proc entry, polkit
# replies "Process not found", and BRLTTY retries about once a second until
# it aborts with SIGTRAP (a core dump in
# polkit_authority_check_authorization_sync). Keyfile-only authorization
# skips polkit entirely; the 'brlapi' group already has read access to
# /etc/brlapi.key.
#
# Run with sudo.

CONF=/etc/brltty.conf

if [ ! -f "$CONF" ]; then
  echo "$CONF not found; set it up first (see brltty-bt.sh)." >&2
  exit 1
fi

cp -a "$CONF" "$CONF.before-authfix" 2>/dev/null || true

if grep -qE '^[[:space:]]*api-parameters' "$CONF"; then
  if grep -q '+polkit' "$CONF"; then
    sed -i 's#\(Auth=keyfile:[^+[:space:]]*\)+polkit#\1#g' "$CONF"
    echo "removed '+polkit' from api-parameters"
  else
    echo "no '+polkit' found; leaving api-parameters as is"
  fi
else
  # The built-in default still carries +polkit, so pin an explicit line.
  echo 'api-parameters Auth=keyfile:/etc/brlapi.key' >>"$CONF"
  echo "added keyfile-only api-parameters line"
fi

echo "--- api-parameters now ---"
grep -nE '^[[:space:]]*api-parameters' "$CONF" || echo "(none)"

systemctl restart brltty
sleep 4

echo "--- status ---"
systemctl is-active brltty

echo "--- log ---"
journalctl -u brltty -n 15 --no-pager
