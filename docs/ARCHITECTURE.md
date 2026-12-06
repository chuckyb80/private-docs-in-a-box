# Architecture

## Networks

| Network | Internet? | Members |
|---|---|---|
| `backend` | **No** (`internal: true`) | Open WebUI, Ollama, Qdrant, Docling, Caddy |
| `frontend` | Yes | Caddy only, publishing ports 80/443 to the office LAN |
| `monitoring` | Yes | node-exporter, DCGM exporter, Prometheus, Grafana (no document data) |

Caddy is the only container that sits on both a published network and the
backend. The services that handle documents therefore have no route out.
CI checks that `backend` stays internal, and `scripts/evidence-pack.sh`
records it for the client.

Models are downloaded by a short-lived helper container (`pull-models.sh`)
or loaded from a USB bundle. The running Ollama never needs internet access.

## Data flow

1. Staff upload a file in Open WebUI.
2. Docling turns it into clean text, including tables and scanned pages.
3. Ollama turns the text into embeddings (`EMBED_MODEL`), which go into Qdrant.
4. For each question, Open WebUI pulls the closest passages from Qdrant and
   sends them with the question to the chat model (`CHAT_MODEL`). The answer
   cites the passages it used.

## Where data lives (Docker volumes)

| Volume | Contents | Backed up |
|---|---|---|
| `pdib_open_webui` | Users, chats, uploaded files, settings | Nightly |
| `pdib_qdrant` | Document index | Nightly |
| `pdib_caddy_data` | HTTPS certificates, access logs | Nightly |
| `pdib_ollama` | Model files | Only with `--with-models` (they can be re-downloaded) |
| `pdib_prometheus`, `pdib_grafana` | Monitoring history | No |

## HTTPS without the internet

Caddy uses `tls internal`, which makes it its own certificate authority. Copy
its root certificate to staff PCs once, and browsers will trust the site:

```bash
docker compose cp caddy:/data/caddy/pki/authorities/local/root.crt ./pdib-root.crt
```

On Windows, double-click the file, choose **Install Certificate**, then
**Local Machine**, then **Trusted Root Certification Authorities**. Or push it
to every PC with Group Policy.

## Remote care over WireGuard (optional)

The client box runs a WireGuard peer to the support server. Set
`MONITOR_BIND` to the box's WireGuard address. The central Prometheus can then
federate from it, and one Grafana shows every client. Document services still
have no internet route, and only monitoring numbers cross the tunnel.

Example scrape job on the central Prometheus:

```yaml
- job_name: clients
  honor_labels: true
  metrics_path: /federate
  params:
    "match[]": ['{job=~"node|gpu"}']
  static_configs:
    - targets: ["10.8.0.11:9090"]   # client A's WireGuard IP
```

## Scaling up later

One box covers most small firms. For a client with several machines, the same
images move to k3s, and Argo CD or Flux can then keep every node in step with
this repo. Don't add that complexity before a client needs it.
