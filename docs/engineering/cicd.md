# CI e CD

Git: [git-workflow.md](./git-workflow.md). Kamal: [../infrastructure/deploy.md](../infrastructure/deploy.md). VPS: [../infrastructure/vps.md](../infrastructure/vps.md).

## CI

`.github/workflows/ci.yml` — PR e push em `develop`, `deploy`, `main`. SQLite no runner. Jobs: Brakeman, bundler-audit, importmap audit, RuboCop, `bin/rails test`, `test:system`.

## CD

`.github/workflows/deploy.yml` — `workflow_dispatch` e push em `main`. Environment `production`. `cp .env.example .env`, grava `config/master.key` e `config/certs/*.pem` a partir dos secrets, `bin/kamal deploy`, `curl` em `/up`.

O job precisa de Docker no runner (ubuntu-latest já tem). Build arm64 é remoto na VPS.

No clone (ou no runner), criar o que não está no git:

| Arquivo | Modelo |
| --- | --- |
| `.env` | `.env.example` |
| `config/master.key` | cofre / secret `RAILS_MASTER_KEY` (32 hex) |
| `config/certs/origin.pem` | `config/certs/origin.pem.example` |
| `config/certs/origin-key.pem` | `config/certs/origin-key.pem.example` |

`.kamal/secrets` só faz `$(cat …)` nesses caminhos.

## Secrets (environment `production`)

| Secret | Arquivo local |
| --- | --- |
| `RAILS_MASTER_KEY` | `config/master.key` |
| `SSH_PRIVATE_KEY` | chave privada do user `deploy` |
| `CERTIFICATE_PEM` | `config/certs/origin.pem` |
| `PRIVATE_KEY_PEM` | `config/certs/origin-key.pem` |

IP e domínio **não** são secret: estão em `.env.example`. Host/IP novo = PR nesse arquivo (e o mesmo `.env` na WSL).

## Proteção

Em `develop` e `main`: PR obrigatória, checks `test` e `lint`. Sem push direto em `main`.
