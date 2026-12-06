#!/usr/bin/env bash
# Nightly backup of chats, settings, the vector index and Caddy's certificates.
# Briefly stops Open WebUI and Qdrant so the copy is consistent (about a minute).
#   ./scripts/backup.sh                 normal
#   ./scripts/backup.sh --with-models   also copy the model files (large)
set -euo pipefail
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/lib.sh"

dest="$(env_get BACKUP_DIR /srv/pdib-backups)"
keep="$(env_get BACKUP_KEEP_DAYS 14)"
stamp="$(date +%Y%m%d-%H%M%S)"
volumes=(open_webui qdrant caddy_data)
[[ "${1:-}" == "--with-models" ]] && volumes+=(ollama)

mkdir -p "$dest/$stamp" logs
log "Backup to $dest/$stamp"

compose stop open-webui qdrant
trap 'compose start qdrant open-webui >/dev/null' EXIT

for v in "${volumes[@]}"; do
  docker run --rm -v "pdib_${v}:/v:ro" -v "$dest/$stamp:/b" alpine:3 \
    tar czf "/b/${v}.tar.gz" -C /v .
  log "  saved $v"
done

compose start qdrant open-webui >/dev/null
trap - EXIT

cp .env "$dest/$stamp/env.backup" && chmod 600 "$dest/$stamp/env.backup"
(cd "$dest/$stamp" && sha256sum ./* > SHA256SUMS)
find "$dest" -mindepth 1 -maxdepth 1 -type d -mtime +"$keep" -exec rm -rf {} +
log "Backup done; kept last $keep days" | tee -a logs/backup.log
