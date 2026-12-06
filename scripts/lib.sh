# shellcheck shell=bash
# Shared helpers for the pdib scripts. Sourced, not run.

PDIB_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export PDIB_ROOT
cd "$PDIB_ROOT" || exit 1

log() { printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*"; }
die() { log "ERROR: $*" >&2; exit 1; }

# Read one value from .env without executing the file.
env_get() {
  local key="$1" default="${2:-}" val
  val="$(grep -E "^${key}=" .env 2>/dev/null | tail -n1 | cut -d= -f2- || true)"
  val="${val%\"}"; val="${val#\"}"
  printf '%s' "${val:-$default}"
}

# Set or replace one value in .env.
env_set() {
  local key="$1" val="$2"
  if grep -qE "^${key}=" .env; then
    sed -i "s|^${key}=.*|${key}=${val}|" .env
  else
    printf '%s=%s\n' "$key" "$val" >> .env
  fi
}

compose() { docker compose "$@"; }

need() { command -v "$1" >/dev/null 2>&1 || die "'$1' is not installed"; }
