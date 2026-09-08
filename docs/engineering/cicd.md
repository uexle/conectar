# CI e CD

O que o GitHub Actions e o Kamal devem fazer. Branches: [git-workflow.md](./git-workflow.md). Servidor: [../infrastructure/vps.md](../infrastructure/vps.md). Contrato da imagem: [../infrastructure/deploy.md](../infrastructure/deploy.md). Nomes dos secrets: [../infrastructure/secrets.md](../infrastructure/secrets.md).

## CI

Workflow: `.github/workflows/ci.yml`. SQLite no runner; sem Postgres/Redis.

Jobs: Brakeman, bundler-audit, importmap audit, RuboCop, `bin/rails test`, `test:system`.

Gatilhos: `pull_request` e `push` em `develop`, `deploy` e `main`. Ruby via `.ruby-version`.

## CD

Workflow: `.github/workflows/deploy.yml`. **Push em `main` dispara o deploy** quando o CD estiver ligado.

Até `https://<apex>/up` 200: só `workflow_dispatch` (o `on.push` fica comentado). Build **linux/arm64** no remote da VPS, registry local, `bin/kamal deploy`.

Primeiro deploy: `bin/kamal setup` **na WSL**, não no Actions — instala Docker na VM. Os seguintes podem ser o workflow. O job grava `config/master.key` e `local/certs/*.pem` a partir dos secrets; o Kamal só faz `$(cat …)` (dotenv não aceita `${VAR:-default}`).

## Secrets (repositório GitHub)

| Secret | Uso |
| --- | --- |
| `RAILS_MASTER_KEY` | credentials de produção (`config/master.key`) |
| `SSH_PRIVATE_KEY` | chave privada `id_ed25519_projeto_api` (entra como **`deploy`**) |
| `CERTIFICATE_PEM` | Origin Certificate (bloco PEM) |
| `PRIVATE_KEY_PEM` | chave do origin cert (bloco PEM) |

Valores e IP desta conta: pasta `local/` (fora do git).

## Proteção

Em `develop` (e depois `main`): PR obrigatório, checks `test` e `lint`. Configurar na UI do GitHub. Sem push direto em `main`.
