#!/usr/bin/env bash
# First-time install (safe to run again). Run from the repo, as a user who can use Docker.
#   ./scripts/install.sh            normal install (pulls images and models)
#   ./scripts/install.sh --offline  install from a bundle already loaded with offline-load.sh
set -euo pipefail
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/lib.sh"

OFFLINE=false
[[ "${1:-}" == "--offline" ]] && OFFLINE=true

need docker
docker compose version >/dev/null 2>&1 || die "Docker Compose plugin missing"
need openssl

# 1. .env with fresh secrets
if [[ ! -f .env ]]; then
  cp .env.example .env
  chmod 600 .env
  log "Created .env from .env.example"
fi
for key in WEBUI_SECRET_KEY QDRANT_API_KEY GRAFANA_ADMIN_PASSWORD; do
  if [[ -z "$(env_get "$key")" ]]; then
    env_set "$key" "$(openssl rand -hex 32)"
    log "Generated $key"
  fi
done

# 2. GPU or CPU
if command -v nvidia-smi >/dev/null 2>&1 && nvidia-smi >/dev/null 2>&1; then
  env_set COMPOSE_FILE "compose.yaml:compose.gpu.yaml"
  log "NVIDIA GPU found: GPU mode on"
else
  sed -i '/^COMPOSE_FILE=/d' .env
  log "No working NVIDIA GPU: CPU mode (slower, still works)"
fi

# 3. Images and models
if [[ "$OFFLINE" == false ]]; then
  log "Pulling images"
  compose --profile monitoring pull
  "$PDIB_ROOT/scripts/pull-models.sh"
fi

# 4. Start
mkdir -p logs
compose up -d
log "Core stack started"
# Monitoring is optional: a problem there must not stop the document stack.
if compose --profile monitoring up -d; then
  log "Monitoring started"
else
  log "WARN: monitoring did not start (the core stack is fine). See the error above."
fi

host="$(env_get PDIB_HOSTNAME docs.local)"
cat <<EOF

Done. Next steps:
  1. Point ${host} at this machine (office DNS or each PC's hosts file).
  2. Open https://${host} and create the FIRST account: it becomes the admin.
  3. In Admin Settings, turn off new sign-ups and add staff accounts yourself.
  4. Install Caddy's root certificate on staff PCs so the browser trusts the site:
       docker compose cp caddy:/data/caddy/pki/authorities/local/root.crt ./pdib-root.crt
  5. Turn on automatic backups and updates: sudo ./scripts/enable-timers.sh
  6. Run the acceptance test with the admin login from step 2:
       ADMIN_EMAIL=... ADMIN_PASSWORD=... ./scripts/selftest.sh
  Grafana (this machine only): http://127.0.0.1:$(env_get GRAFANA_PORT 3000)  user: admin, password in .env
EOF
