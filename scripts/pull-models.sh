#!/usr/bin/env bash
# Download the chat and embedding models into the Ollama volume.
# The running Ollama container has no internet (internal network), so this
# uses a short-lived helper container on the default network instead.
set -euo pipefail
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/lib.sh"

chat="$(env_get CHAT_MODEL qwen3:8b)"
embed="$(env_get EMBED_MODEL nomic-embed-text)"
tag="$(env_get OLLAMA_TAG latest)"

docker volume create pdib_ollama >/dev/null
log "Pulling models: $chat, $embed"
docker run --rm \
  -v pdib_ollama:/root/.ollama \
  -e CHAT="$chat" -e EMBED="$embed" \
  --entrypoint /bin/sh "ollama/ollama:${tag}" -c '
    ollama serve >/dev/null 2>&1 &
    for i in $(seq 1 30); do ollama list >/dev/null 2>&1 && break; sleep 1; done
    ollama pull "$CHAT" && ollama pull "$EMBED"
  '
log "Models ready"
