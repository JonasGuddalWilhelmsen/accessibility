#!/bin/bash
set -u
CONF=/etc/brltty.conf

echo "1) installing brltty-at-spi2 ..."
if ! rpm -q brltty-at-spi2 >/dev/null 2>&1; then
  dnf install -y brltty-at-spi2 >/tmp/dnf-brltty-atspi.log 2>&1
  rc=$?
  if [ $rc -ne 0 ]; then
    echo "dnf failed ($rc):"
    tail -25 /tmp/dnf-brltty-atspi.log
    exit 1
  fi
fi
ls -l /usr/lib64/brltty/libbrlttyxa2.so 2>&1

echo "2) setting screen driver to a2 ..."
cp -a "$CONF" "$CONF.before-atspi" 2>/dev/null || true
if grep -q '^screen-driver' "$CONF"; then
  sed -i 's|^screen-driver.*|screen-driver a2|' "$CONF"
else
  echo 'screen-driver a2' >> "$CONF"
fi

echo "3) giving brltty access to the user session bus ..."
REAL_USER="${SUDO_USER:-$USER}"
RUNTIME_DIR="/run/user/$(id -u "$REAL_USER")"
mkdir -p /etc/systemd/system/brltty.service.d
cat > /etc/systemd/system/brltty.service.d/session-bus.conf <<EOF
[Service]
Environment=XDG_RUNTIME_DIR=$RUNTIME_DIR
Environment=DBUS_SESSION_BUS_ADDRESS=unix:path=$RUNTIME_DIR/bus
EOF

systemctl daemon-reload
systemctl restart brltty
sleep 5

echo "--- config ---"
grep -vE '^\s*#|^\s*$' "$CONF"
echo "--- status ---"
systemctl is-active brltty
echo "--- log ---"
journalctl -u brltty -n 40 --no-pager
