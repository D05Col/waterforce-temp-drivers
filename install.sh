#!/bin/sh
# Install (or update) waterforce-tempd as a system service that runs from boot.
set -eu
[ "$(id -u)" -eq 0 ] || exec sudo sh "$0" "$@"
cd "$(dirname "$0")"

install -Dm755 waterforce-tempd /usr/local/bin/waterforce-tempd
install -Dm644 waterforce-tempd.service /etc/systemd/system/waterforce-tempd.service
systemctl daemon-reload
systemctl enable waterforce-tempd.service
systemctl restart waterforce-tempd.service
systemctl --no-pager --lines=0 status waterforce-tempd.service
