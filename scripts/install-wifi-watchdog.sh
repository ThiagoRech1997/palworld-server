#!/usr/bin/env bash
# Instala o watchdog do Wi-Fi (rodar com sudo).
set -euo pipefail

SRC="$(cd "$(dirname "$0")" && pwd)"

mkdir -p /opt/palworld-host
cp "$SRC/wifi-watchdog.sh" /opt/palworld-host/
chmod +x /opt/palworld-host/wifi-watchdog.sh
cp "$SRC/wifi-watchdog.service" /etc/systemd/system/
systemctl daemon-reload
systemctl enable --now wifi-watchdog
systemctl --no-pager --lines=0 status wifi-watchdog
echo "OK: watchdog instalado e rodando"
