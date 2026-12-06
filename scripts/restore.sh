#!/usr/bin/env bash
# Restore a backup made by backup.sh. Overwrites current data.
#   ./scripts/restore.sh /srv/pdib-backups/20261206-021500
set -euo pipefail
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/lib.sh"

src="${1:?usage: restore.sh <backup folder>}"
[[ -f "$src/SHA256SUMS" ]] || die "No SHA256SUMS in $src"
(cd "$src" && sha256sum -c --quiet SHA256SUMS) || die "Checksum mismatch, not restoring"

read -r -p "This replaces current chats, documents and settings. Type RESTORE to continue: " ok
[[ "$ok" == "RESTORE" ]] || die "Cancelled"

compose --profile monitoring down
for f in "$src"/*.tar.gz; do
  v="$(basename "$f" .tar.gz)"
  docker volume create "pdib_${v}" >/dev/null
  docker run --rm -v "pdib_${v}:/v" -v "$src:/b:ro" alpine:3 \
    sh -c "find /v -mindepth 1 -delete && tar xzf /b/${v}.tar.gz -C /v"
  log "Restored $v"
done
compose --profile monitoring up -d
log "Restore complete"
