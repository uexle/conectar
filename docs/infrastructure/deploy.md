# Kamal (`config/deploy.yml`)

O que o arquivo de deploy precisa garantir. Passos no servidor: [vps.md](./vps.md). Workflow: [../engineering/cicd.md](../engineering/cicd.md).

Antes do primeiro `kamal deploy`:

1. VM SSH + Docker (Kamal pode instalar Docker).
2. Secrets no GitHub (incluindo origin cert).
3. DNS apex + wildcard no IP (só com 443 na origem se for HTTPS).
4. Volume `projeto_api_storage:/rails/storage`.
5. `builder.arch: arm64`.
6. Proxy: origin cert, `forward_headers: true`, **sem** `host:` único.
7. `SOLID_QUEUE_IN_PUMA: true`.

Garantir: `GET /up` → 200; imagem sem SQLite de dados nem blobs.

Não no v1: vários hosts web, accessory Redis/Postgres, Kubernetes, LB Oracle, Let's Encrypt wildcard.
