# Security evidence

Firms in regulated work have to show where client data goes and who can
reach it. This stack produces that evidence automatically.

## What gets recorded

| Evidence | Where it comes from | How often |
|---|---|---|
| Document services have no internet route | `docker network inspect pdib_backend` (in the evidence pack); also checked in CI | Every build, plus monthly |
| Exact software versions running | `logs/update-*.log` (image digests); `.env.example` pins each image by digest | Every update |
| It works end to end, and the document services have no internet route | `logs/selftest-*.log` (PASS/FAIL lines; newest one goes in the evidence pack) | Before handover, after updates |
| Known vulnerabilities in those images | CI Trivy image reports | Every push, plus weekly |
| No secrets committed to the template | CI gitleaks (fails the build) | Every push |
| Code and config problems | CI Semgrep and Trivy config reports | Every push |
| Who connected and when | Caddy access log (JSON, 90 days) | Continuous |
| Backups ran and are intact | `logs/backup.log`, `SHA256SUMS` in each backup | Nightly |
| Firewall rules | `ufw status verbose` (in the evidence pack) | Monthly |

CI reports are kept as GitHub Actions artifacts for 90 days. Download each
month's set and file it with the client's evidence pack.

## Monthly evidence pack

```bash
./scripts/evidence-pack.sh
```

This produces `evidence-YYYYMMDD.tar.gz` with a summary, the image list,
update and backup logs, the access log and firewall state. It contains no
document content.

## Notes for client conversations

- In Canada, PIPEDA (and provincial laws such as Ontario's PHIPA for health
  information) expects firms to know where personal information is stored and
  to protect it. A box in their office, with no route out, makes that easy to
  explain.
- For US healthcare clients covered by HIPAA: if you, as the installer, can
  access patient information (on-site or over WireGuard), the clinic will
  probably want a Business Associate Agreement with you. Plan for that before
  the first healthcare job.
- Open WebUI has user accounts and admin roles. Turn off public sign-up after
  creating the admin, and give each staff member their own login.

*This is practical guidance, not legal advice. The client's own lawyer or
privacy officer has the final word.*
