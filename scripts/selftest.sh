#!/usr/bin/env bash
# pass/fail always return 0, so "A && pass || fail" is safe in this file.
# shellcheck disable=SC2015
# Acceptance test for a finished install. Run it before handover and after big updates.
#   ADMIN_EMAIL=you@firm.com ./scripts/selftest.sh     (asks for the admin's password)
#   FIX=1 ADMIN_EMAIL=... ./scripts/selftest.sh         (also corrects the web UI file mode)
# It signs in with an existing admin account (it never creates one), uploads a small
# sample PDF, checks Docling read it, asks the model a question about it, checks the
# answer used the document, deletes the sample, and proves the document services
# cannot reach the internet. Needs curl and python3 (both standard on Ubuntu).
set -uo pipefail
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/lib.sh"

: "${ADMIN_EMAIL:?set ADMIN_EMAIL to an existing admin login}"
if [[ -z "${ADMIN_PASSWORD:-}" ]]; then
  read -r -s -p "Password for ${ADMIN_EMAIL}: " ADMIN_PASSWORD; echo
fi
export ADMIN_EMAIL ADMIN_PASSWORD
need curl
need python3

# Keep a dated copy of the results; evidence-pack.sh adds the newest to the client's pack.
mkdir -p logs
report="logs/selftest-$(date +%Y%m%d-%H%M%S).log"
exec > >(tee -a "$report") 2>&1
log "Selftest on $(hostname), template $(git rev-parse --short HEAD 2>/dev/null || echo n/a)"

host="$(env_get PDIB_HOSTNAME docs.local)"
port="$(env_get HTTPS_PORT 443)"
bind="$(env_get BIND_ADDR 127.0.0.1)"
[[ "$bind" == "0.0.0.0" ]] && bind=127.0.0.1
model="$(env_get CHAT_MODEL qwen3:8b)"
base="https://${host}:${port}"
pdf="$PDIB_ROOT/tests/sample-policy.pdf"
CURL=(curl -sk --resolve "${host}:${port}:${bind}" --max-time 300)
# Secrets never go on curl's command line (other users can read it in `ps`).
tmp="$(mktemp -d)"; chmod 700 "$tmp"; trap 'rm -rf "$tmp"' EXIT
failures=0
pass() { printf 'PASS  %s\n' "$*"; }
fail() { printf 'FAIL  %s\n' "$*"; failures=$((failures + 1)); }
json() { python3 -c "import sys,json
try: d=json.load(sys.stdin)
except Exception: d={}
for k in sys.argv[1].split('.'):
    d = d[int(k)] if isinstance(d, list) else (d or {}).get(k)
print('' if d is None else d)" "$1"; }

# 1. HTTPS front door
code="$("${CURL[@]}" -o /dev/null -w '%{http_code}' "$base/health")"
[[ "$code" == 200 ]] && pass "HTTPS through Caddy" || fail "HTTPS /health returned $code"

# 2. Sign in
creds="$(python3 -c 'import json,os;print(json.dumps({"email":os.environ["ADMIN_EMAIL"],"password":os.environ["ADMIN_PASSWORD"]}))')"
tok="$(printf '%s' "$creds" | "${CURL[@]}" -H 'Content-Type: application/json' -d @- "$base/api/v1/auths/signin" | json token)"
unset creds
[[ -n "$tok" ]] && pass "signed in as admin" || { fail "sign-in failed"; exit 1; }
printf 'Authorization: Bearer %s\n' "$tok" > "$tmp/auth"; unset tok
auth=(-H "@$tmp/auth")

# 2b. File mode the web UI uses. API calls (below) always preload files, so they pass
# even when staff in the browser would get answers that ignore the document.
# On an existing install the stored setting wins over .env; FIX=1 writes it.
want_fc="$(env_get FUNCTION_CALLING legacy)"
cfg="$("${CURL[@]}" "${auth[@]}" "$base/api/v1/configs/models")"
have_fc="$(json DEFAULT_MODEL_PARAMS.function_calling <<<"$cfg")"
if [[ "${have_fc:-native}" == "$want_fc" ]]; then
  pass "web UI file mode is $want_fc"
elif [[ "${FIX:-0}" == 1 ]]; then
  new="$(python3 -c 'import sys,json
d=json.loads(sys.argv[1]); p=d.get("DEFAULT_MODEL_PARAMS") or {}
p["function_calling"]=sys.argv[2]; d["DEFAULT_MODEL_PARAMS"]=p; print(json.dumps(d))' "$cfg" "$want_fc")"
  got="$(printf '%s' "$new" | "${CURL[@]}" "${auth[@]}" -H 'Content-Type: application/json' -d @- \
    "$base/api/v1/configs/models" | json DEFAULT_MODEL_PARAMS.function_calling)"
  [[ "$got" == "$want_fc" ]] && pass "web UI file mode set to $want_fc (was ${have_fc:-native})" || fail "could not set web UI file mode"
else
  fail "web UI file mode is ${have_fc:-native}, .env wants $want_fc: browser answers may ignore attached files (re-run with FIX=1)"
fi

# 3. Upload and read a PDF (Docling)
fid="$("${CURL[@]}" "${auth[@]}" -F "file=@$pdf" "$base/api/v1/files/" | json id)"
if [[ -z "$fid" ]]; then
  fail "upload failed"
else
  st=""
  for _ in $(seq 1 60); do
    st="$("${CURL[@]}" "${auth[@]}" "$base/api/v1/files/$fid/process/status" | json status)"
    [[ "$st" == completed || "$st" == failed ]] && break
    sleep 5
  done
  text="$("${CURL[@]}" "${auth[@]}" "$base/api/v1/files/$fid" | json data.content)"
  grep -q '11 years' <<<"$text" && pass "Docling read the PDF" || fail "PDF text not extracted (status: ${st:-unknown})"

  # 4. Ask about it (retrieval + local model)
  body="$(python3 -c 'import json,sys;print(json.dumps({"model":sys.argv[1],"stream":False,
    "messages":[{"role":"user","content":"How many years are patient x-rays kept, and who approves early destruction?"}],
    "files":[{"type":"file","id":sys.argv[2]}]}))' "$model" "$fid")"
  answer="$("${CURL[@]}" "${auth[@]}" -H 'Content-Type: application/json' -d "$body" \
    "$base/api/chat/completions" | json choices.0.message.content)"
  printf '      answer: %s\n' "$(tr '\n' ' ' <<<"$answer" | cut -c1-200)"
  grep -qw '11' <<<"$answer" && grep -qi 'priya' <<<"$answer" \
    && pass "answer came from the document" || fail "answer did not use the document"

  "${CURL[@]}" "${auth[@]}" -X DELETE -o /dev/null "$base/api/v1/files/$fid" && log "sample file removed"
fi

# 5. Network isolation, by IP so a DNS fault can't fake a pass
probe() { docker run --rm --network "$1" alpine:3 sh -c 'nc -z -w 6 1.1.1.1 443' >/dev/null 2>&1; }
if probe pdib_frontend; then
  probe pdib_backend && fail "backend network CAN reach the internet" || pass "backend network has no internet route"
  if compose exec -T open-webui python3 -c "import socket;socket.create_connection(('1.1.1.1',443),6)" 2>/dev/null; then
    fail "open-webui CAN reach the internet"
  else
    pass "open-webui cannot reach the internet"
  fi
else
  log "SKIP  isolation check: this machine has no internet, so there is nothing to compare against"
fi

echo
if (( failures == 0 )); then log "All checks passed"; else log "$failures check(s) failed"; fi
log "Report saved: $report"
exit $(( failures > 0 ))
