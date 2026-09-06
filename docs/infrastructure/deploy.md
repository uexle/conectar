# Deploy (direção)

Ferramenta: **Kamal 2**, gerada pelo Rails 8. Destino: **um VPS Ampere (arm64) com Docker**. Passo a passo com IP, DNS e certificados: pasta `local/` na máquina do operador (fora do git).

O que precisa existir antes do primeiro `kamal deploy`:

1. VPS acessível por SSH com Docker (Kamal pode instalar Docker na primeira vez).
2. Usuário SSH e chave correspondente no GitHub Secrets.
3. Apex + wildcard DNS apontando para o IP (portal, `admin`, tenants). Corte DNS só com 443 na origem.
4. `RAILS_MASTER_KEY` nos secrets.
5. Conta GHCR (`GITHUB_TOKEN` do Actions com `packages: write`).
6. Volume persistente mapeado para `/rails/storage` em `config/deploy.yml`.
7. Origin Certificate da Cloudflare no kamal-proxy (`forward_headers: true`). Sem `host:` único.
8. `builder.arch: arm64`.

O que o deploy deve garantir:

- Healthcheck `GET /up` → 200
- Zero downtime nas atualizações de app (Kamal proxy)
- A imagem não contém SQLite de dados nem blobs de usuário

O que **não** fazer no v1:

- Múltiplos hosts web (SQLite local não compartilha entre máquinas)
- Accessory Redis/Postgres
- Kubernetes
- Load balancer Oracle
- Let's Encrypt wildcard no kamal-proxy

Passo a passo de secrets e do workflow: [../engineering/cicd.md](../engineering/cicd.md). Implementação: primeira task depois do repositório existir.
