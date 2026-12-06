#!/usr/bin/env bash
# Build an air-gap bundle on a machine WITH internet: template + all images + models.
# Carry the .tar to the client box on a USB drive, then run offline-load.sh there.
set -euo pipefail
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/lib.sh"

[[ -f .env ]] || cp .env.example .env
out="pdib-bundle-$(date +%Y%m%d).tar"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

mapfile -t images < <(COMPOSE_FILE=compose.yaml:compose.gpu.yaml \
  WEBUI_SECRET_KEY=x QDRANT_API_KEY=x GRAFANA_ADMIN_PASSWORD=x \
  docker compose --profile monitoring config --images | sort -u)
images+=("alpine:3" "ollama/ollama:$(env_get OLLAMA_TAG latest)")

log "Pulling ${#images[@]} images"
for img in "${images[@]}"; do docker pull -q "$img"; done
docker save -o "$work/images.tar" "${images[@]}"

"$PDIB_ROOT/scripts/pull-models.sh"
docker run --rm -v pdib_ollama:/v:ro -v "$work:/b" alpine:3 tar cf /b/models.tar -C /v .

git archive --format=tar -o "$work/template.tar" HEAD 2>/dev/null \
  || tar cf "$work/template.tar" --exclude=.env --exclude=.git --exclude=logs .

(cd "$work" && sha256sum ./*.tar > SHA256SUMS && tar cf "$PDIB_ROOT/$out" ./*)
log "Bundle ready: $out ($(du -h "$out" | cut -f1))"
