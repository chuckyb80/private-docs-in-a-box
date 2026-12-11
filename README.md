# Private Docs in a Box

A private ChatGPT-style assistant for a firm's own documents. It runs on one
machine in their office, and their files, questions and answers never leave it.

Built for businesses that can't send client files to a cloud AI: law,
accounting, healthcare, insurance and finance.

```
 Staff browser ──HTTPS──▶ Caddy ──▶ Open WebUI ──▶ Ollama (local model)
                                         │
                                         ├──▶ Docling (reads PDFs, Word, scans)
                                         └──▶ Qdrant  (searchable document index)

 Everything right of Caddy is on an internal Docker network with no internet route.
```

## What the client gets

- **Chat with their documents.** Upload contracts, policies or files, ask
  questions in plain English, and get answers that cite the source.
- **No cloud.** The model, the document index and the chat history all live on
  their hardware. The document services have no network path to the internet.
- **Works air-gapped.** It can be installed and updated from a USB drive.
- **Proof, not promises.** Every build is scanned for security problems,
  every update logs the exact software versions, and a monthly evidence pack
  records it all (see [docs/SECURITY-EVIDENCE.md](docs/SECURITY-EVIDENCE.md)).
- **Looked after.** Nightly backups, weekly updates, and optional remote
  health monitoring over WireGuard.

## Quick start (one Ubuntu machine)

```bash
git clone https://github.com/Chuckyb80/private-docs-in-a-box.git /opt/pdib
cd /opt/pdib
./scripts/install.sh            # creates secrets, detects the GPU, pulls models, starts
sudo ./scripts/enable-timers.sh # nightly backup + weekly update
```

Then open `https://docs.local` (or whatever `PDIB_HOSTNAME` is set to), and
create the first account, which becomes the admin.

Then prove it works end to end:

```bash
ADMIN_EMAIL=you@firm.com ./scripts/selftest.sh   # asks for the password
```

The first run on a new box may report the web UI file mode as wrong: Open WebUI keeps
its own copy of that setting. Run it once with `FIX=1` in front to correct it. Without
this, answers in the browser can ignore attached files even though the API test passes.

## Tested

First real install: WSL2 Ubuntu on Windows 11, Docker 29, CPU mode with `qwen3:0.6b`
(Dec 2026). HTTPS, PDF reading with Docling, cited answers, backup, update and the
evidence pack all worked, and the backend network had no internet route (checked by
IP against a normal network as a control). Expect about 30 GB of images on first
pull; the Docling image alone is about 14 GB.

To set up a fresh box from your laptop instead, use the Ansible playbook
in [ansible/](ansible/site.yml). It installs Docker, the NVIDIA toolkit and
the firewall, then installs the stack.

## Hardware

| Size | Example | Good for |
|---|---|---|
| Small | Desktop with a 12 GB NVIDIA card | 1-10 staff, 7-14B models |
| Medium | Workstation with 16-24 GB of GPU memory | 10-30 staff, larger models |
| CPU only | Any modern 8-core with 32 GB RAM | Pilots and demos (slow) |

## What's inside

| Path | Purpose |
|---|---|
| `compose.yaml` | The stack: Caddy, Open WebUI, Ollama, Qdrant, Docling, plus a monitoring profile |
| `compose.gpu.yaml` | NVIDIA GPU add-on (switched on automatically) |
| `scripts/` | install, update, backup, restore, offline bundle/load, evidence pack |
| `systemd/` | Nightly backup and weekly update timers |
| `ansible/` | Prepares a bare Ubuntu box from scratch |
| `monitoring/` | Prometheus and Grafana with a ready-made box-health dashboard |
| `.github/workflows/ci.yml` | Lint, secret scan, Semgrep, Trivy config and image scans |

## Day-to-day commands

```bash
./scripts/update.sh                 # update now
./scripts/backup.sh                 # back up now
./scripts/restore.sh <backup-dir>   # restore
./scripts/selftest.sh               # acceptance test: HTTPS, PDF upload, cited answer, no internet route
./scripts/evidence-pack.sh          # monthly evidence pack for the client
./scripts/offline-bundle.sh         # build a USB bundle (on a machine with internet)
./scripts/offline-load.sh <bundle>  # install/update an air-gapped box
```

## Built with

Ollama, Open WebUI, Qdrant, Docling, Caddy, Prometheus, Grafana, Docker,
Ansible and GitHub Actions. All of them are free and open source or
source-available. Their licences are listed in
[THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md).

## Who built it

Chuck Briand. I set up private, self-hosted AI for data-sensitive businesses.
If you want this running in your office, open an issue or get in touch through
GitHub.

MIT licensed. See [LICENSE](LICENSE).
