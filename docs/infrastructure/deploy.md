# Kamal (`config/deploy.yml`)

Valores: environment `production` no GitHub (Variables + Secrets). Contrato dos nomes: [`.env.example`](../../.env.example). VPS nova: [vps.md](./vps.md).

## Contrato

- Um host web. SSH `KAMAL_SSH_USER` (grupo `docker`, sem sudo). `ubuntu` só no bootstrap.
- Registry **local** `localhost:5555` (loopback na máquina que dispara o deploy + túnel SSH). Sem GHCR no v1: o Kamal 2.12 faz `docker login -p` e o Docker 29 recusa.
- Volume `projeto_api_storage:/rails/storage`. Sem isso cada deploy apaga dados.
- `builder.arch: arm64` e `builder.remote` na própria VM (o runner do Actions é amd64).
- Proxy: origin cert, `forward_headers: true`, `hosts` = apex + `*.apex`. Sem Let's Encrypt. Sem um hostname só.
- Env claro (`APP_HOST`, `SOLID_QUEUE_IN_PUMA`, `WEB_CONCURRENCY`) e secret `RAILS_MASTER_KEY` vêm de `.env` + `.kamal/secrets`.

A máquina que dispara o Kamal (WSL ou runner) precisa de Docker. O primeiro `bin/kamal setup` é na WSL (instala Docker na VM). Depois: `bin/kamal deploy` ou o CD.

No clone, criar `.env`, `config/master.key` e `config/certs/*.pem` com os valores da environment `production` — os `*.example` só documentam nomes e formato. Garantir `GET /up` → 200.

Não no v1: vários hosts web, accessory Redis/Postgres, Kubernetes, LB Oracle, Let's Encrypt wildcard, GHCR.
