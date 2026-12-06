#!/usr/bin/env bash
# Install the systemd timers: nightly backup, weekly update. Run with sudo.
set -euo pipefail
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/lib.sh"

[[ $EUID -eq 0 ]] || die "Run with sudo"
for unit in systemd/*.service systemd/*.timer; do
  sed "s|/opt/pdib|${PDIB_ROOT}|g" "$unit" > "/etc/systemd/system/$(basename "$unit")"
done
systemctl daemon-reload
systemctl enable --now pdib-backup.timer pdib-update.timer
systemctl list-timers 'pdib-*' --no-pager
