#!/usr/bin/env bash
# Collect a dated evidence pack for the client (monthly, or before an audit):
# network isolation proof, running image digests, update and backup history,
# recent access log, and firewall state. No document content is included.
set -euo pipefail
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/lib.sh"

out="evidence-$(date +%Y%m%d)"
mkdir -p "$out"

{
  echo "# Evidence pack - $(date -Iseconds)"
  echo "Host: $(hostname)   Template: $(git rev-parse --short HEAD 2>/dev/null || echo n/a)"
  echo
  echo "## Backend network is internal (no internet for document services)"
  docker network inspect pdib_backend --format 'internal={{.Internal}}  containers={{range .Containers}}{{.Name}} {{end}}'
  echo
  echo "## Published ports"
  compose ps --format 'table {{.Service}}\t{{.Ports}}'
} > "$out/summary.md"

latest_selftest="$(find logs -name 'selftest-*.log' -printf '%T@ %p\n' 2>/dev/null | sort -n | tail -n 1 | cut -d' ' -f2-)"
if [[ -n "$latest_selftest" ]]; then
  {
    echo
    echo "## Latest acceptance test ($(basename "$latest_selftest"))"
    grep -E '^(PASS|FAIL|SKIP)|All checks passed|check\(s\) failed' "$latest_selftest"
  } >> "$out/summary.md"
  cp "$latest_selftest" "$out/"
else
  printf '\n## Latest acceptance test\nNone on file: run scripts/selftest.sh before the next pack.\n' >> "$out/summary.md"
fi

compose --profile monitoring images > "$out/images.txt"
cp logs/update-*.log "$out/" 2>/dev/null || true
cp logs/backup.log "$out/" 2>/dev/null || true
compose cp caddy:/data/logs/access.log "$out/access.log" 2>/dev/null || true
# Written as the current user on purpose; sudo is only needed to read ufw.
# shellcheck disable=SC2024
(command -v ufw >/dev/null && sudo -n ufw status verbose > "$out/firewall.txt") 2>/dev/null || true

tar czf "$out.tar.gz" "$out" && rm -rf "$out"
log "Evidence pack: $out.tar.gz"
