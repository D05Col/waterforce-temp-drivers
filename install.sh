#!/bin/sh
# Install (or update) waterforce-tempd as a system service that runs from boot.
#   ./install.sh               install or update
#   ./install.sh --uninstall   stop and remove it
set -eu
[ "$(id -u)" -eq 0 ] || exec sudo sh "$0" "$@"
cd "$(dirname "$0")"

BIN=/usr/local/bin/waterforce-tempd
UNIT=/etc/systemd/system/waterforce-tempd.service

if [ "${1:-}" = "--uninstall" ]; then
    systemctl disable --now waterforce-tempd.service 2>/dev/null || true
    rm -f "$BIN" "$UNIT"
    systemctl daemon-reload
    echo "waterforce-tempd removed. The cooler holds the last temperature it was sent."
    exit 0
fi

command -v python3 >/dev/null || { echo "python3 is required" >&2; exit 1; }
command -v systemctl >/dev/null || { echo "systemd is required" >&2; exit 1; }
# Fail now, not in a restart loop, if there is no usable CPU sensor or cooler.
python3 -I ./waterforce-tempd --once

install -Dm755 waterforce-tempd "$BIN"
install -Dm644 waterforce-tempd.service "$UNIT"
systemctl daemon-reload
systemctl enable waterforce-tempd.service
systemctl restart waterforce-tempd.service
systemctl --no-pager --lines=0 status waterforce-tempd.service
