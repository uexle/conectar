# CI e CD

O que o GitHub Actions e o Kamal devem fazer. Branches: [git-workflow.md](./git-workflow.md). Servidor: [../infrastructure/vps.md](../infrastructure/vps.md). Contrato da imagem: [../infrastructure/deploy.md](../infrastructure/deploy.md).

## CI

Workflow: `.github/workflows/ci.yml`. SQLite no runner; sem Postgres/Redis.

Jobs: Brakeman, bundler-audit, importmap audit, RuboCop, `bin/rails test`, `test:system`.

Gatilhos: `pull_request` e `push` em `develop`, `deploy` e `main`. Ruby via `.ruby-version`.

## CD

Workflow separado (ainda a criar na task de engenharia). **Push em `main` dispara o deploy** quando o CD estiver ligado.

Até `/up` 200 no apex: só `workflow_dispatch`. Depois: `on: push` em `main`. Build **linux/arm64**, login GHCR, `bin/kamal deploy`.

## Secrets (repositório GitHub)

| Secret | Uso |
| --- | --- |
| `RAILS_MASTER_KEY` | credentials de produção |
| `SSH_PRIVATE_KEY` | SSH da VPS |
| `KAMAL_REGISTRY_PASSWORD` | GHCR (`GITHUB_TOKEN` com `packages: write`) |
| origin cert / key | nomes que `config/deploy.yml` esperar |

Valores e IP desta conta: pasta `local/` (fora do git).

## Proteção

Em `develop` (e depois `main`): PR obrigatório, checks `test` e `lint`. Configurar na UI do GitHub.
