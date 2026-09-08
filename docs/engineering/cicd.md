# CI e CD

Git: [git-workflow.md](./git-workflow.md). Kamal: [../infrastructure/deploy.md](../infrastructure/deploy.md). VPS: [../infrastructure/vps.md](../infrastructure/vps.md).

## CI

`.github/workflows/ci.yml` — PR e push em `develop`, `deploy`, `main`. SQLite no runner. Jobs: Brakeman, bundler-audit, importmap audit, RuboCop, `bin/rails test`, `test:system`.

## CD

`.github/workflows/deploy.yml` — `workflow_dispatch` e push em `main`. Environment `production`.

O job **monta** `.env` a partir das Variables (não copia `.env.example`), grava os arquivos dos Secrets, `bin/kamal deploy`, `curl` em `/up`. Docker no runner (ubuntu-latest). Build arm64 remoto na VPS.

`.env.example` lista os nomes. `.pem.example` mostra o formato PEM. Nenhum dos dois é valor de produção.

Na WSL, criar os gitignored com os **mesmos valores** da environment (cofre / GitHub), não com o conteúdo do example.

| Arquivo | Valor vem de |
| --- | --- |
| `.env` | Variables (`KAMAL_HOST`, `APP_HOST`, `KAMAL_SSH_USER`, `WEB_CONCURRENCY`) |
| `config/master.key` | Secret `RAILS_MASTER_KEY` |
| `config/certs/origin.pem` | Secret `CERTIFICATE_PEM` |
| `config/certs/origin-key.pem` | Secret `PRIVATE_KEY_PEM` |

`.kamal/secrets` só faz `$(cat …)` nesses caminhos.

## Environment `production`

**Variables** (não são segredo — IP e domínio públicos):

| Variable | Uso |
| --- | --- |
| `KAMAL_HOST` | IPv4 da VPS |
| `APP_HOST` | apex |
| `KAMAL_SSH_USER` | opcional, default `deploy` |
| `WEB_CONCURRENCY` | opcional, default `2` |

**Secrets:**

| Secret | Arquivo no runner / na WSL |
| --- | --- |
| `RAILS_MASTER_KEY` | `config/master.key` |
| `SSH_PRIVATE_KEY` | chave do user `deploy` (só no agent) |
| `CERTIFICATE_PEM` | `config/certs/origin.pem` |
| `PRIVATE_KEY_PEM` | `config/certs/origin-key.pem` |

IP novo: atualizar `vars.KAMAL_HOST` (e o `.env` local). Sem PR só por causa do IP.

## Proteção

Em `develop` e `main`: PR obrigatória, checks `test` e `lint`. Sem push direto em `main`.
