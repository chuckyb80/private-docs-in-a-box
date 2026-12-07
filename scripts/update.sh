#!/usr/bin/env bash
# Pull the latest template and images, restart, and log exactly what is running.
#   ./scripts/update.sh            online box
#   ./scripts/update.sh --offline  air-gapped box (after offline-load.sh)
set -euo pipefail
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/lib.sh"

OFFLINE=false
[[ "${1:-}" == "--offline" ]] && OFFLINE=true

mkdir -p logs
logfile="logs/update-$(date +%Y%m%d-%H%M%S).log"
exec > >(tee -a "$logfile") 2>&1

log "Update started (offline=$OFFLINE)"
log "Template before: $(git rev-parse --short HEAD 2>/dev/null || echo 'not a git checkout')"

if [[ "$OFFLINE" == false ]]; then
  if git remote get-url origin >/dev/null 2>&1; then
    git pull --ff-only || log "WARN: git pull failed, keeping current template"
  fi
  compose --profile monitoring pull
fi

compose up -d --remove-orphans
# Monitoring is optional: a problem there must not stop the document stack.
compose --profile monitoring up -d || log "WARN: monitoring did not start (the core stack is fine)"
log "Template after: $(git rev-parse --short HEAD 2>/dev/null || echo 'n/a')"

log "Running images (evidence record):"
compose --profile monitoring images --format json 2>/dev/null \
  || compose --profile monitoring images

docker image prune -f >/dev/null
find logs -name 'update-*.log' -mtime +365 -delete
log "Update finished. Log: $logfile"
