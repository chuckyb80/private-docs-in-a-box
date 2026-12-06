# Third-party licences

This repo only contains configuration and scripts. The stack downloads and
runs the software below, which keep their own licences. Check this list again
when you add a component or change a model.

| Component | Licence | What it means for client installs |
|---|---|---|
| Ollama | MIT | Free for commercial use |
| Open WebUI (v0.6.6+) | BSD-3-Clause plus a branding clause | Free for commercial use at any number of users **as long as the "Open WebUI" name and logo stay visible**. Rebranding is allowed only with 50 or fewer end users in any 30-day window, with written permission, or with an enterprise licence. This stack keeps the branding and only sets `WEBUI_NAME`. |
| Qdrant | Apache-2.0 | Free for commercial use |
| Docling / docling-serve | MIT | Free for commercial use |
| Caddy | Apache-2.0 | Free for commercial use |
| Prometheus, node_exporter | Apache-2.0 | Free for commercial use |
| NVIDIA DCGM exporter | Apache-2.0 | Free for commercial use (the NVIDIA driver has its own licence) |
| Grafana | AGPL-3.0 | Fine to run unmodified. If you modify Grafana itself and offer it to others, you must share those changes. |
| Ansible (ansible-core) | GPL-3.0 | Free. It's a tool you run; your playbooks don't become GPL. |
| Docker Engine | Apache-2.0 | Free. (Docker Desktop is a different product with paid tiers; servers don't need it.) |

## AI models

Every model has its own licence. Check before using one for a paying client.

| Model (default) | Licence |
|---|---|
| `qwen3:8b` (chat) | Apache-2.0 |
| `nomic-embed-text` (embeddings) | Apache-2.0 |

Some popular alternatives come with conditions: Llama models use Meta's
community licence, and Gemma models use Google's terms. Read them first.

*This is a practical summary, not legal advice.*
