#!/usr/bin/env bash
# Load a bundle from offline-bundle.sh on an air-gapped box, then install or update.
#   ./scripts/offline-load.sh /media/usb/pdib-bundle-20261206.tar
set -euo pipefail
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/lib.sh"

bundle="${1:?usage: offline-load.sh <bundle.tar>}"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

tar xf "$bundle" -C "$work"
(cd "$work" && sha256sum -c --quiet SHA256SUMS) || die "Bundle checksum mismatch"

log "Loading images"
docker load -i "$work/images.tar"
log "Loading models"
docker volume create pdib_ollama >/dev/null
docker run --rm -v pdib_ollama:/v -v "$work:/b:ro" alpine:3 tar xf /b/models.tar -C /v
log "Updating template files"
tar xf "$work/template.tar" -C "$PDIB_ROOT"

if [[ -n "$(env_get WEBUI_SECRET_KEY)" ]]; then
  "$PDIB_ROOT/scripts/update.sh" --offline
else
  "$PDIB_ROOT/scripts/install.sh" --offline
fi
