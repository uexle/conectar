# CI/CD — direcionamento

Implementar na **primeira task** depois do `rails new` e do remoto GitHub. Este arquivo diz o que construir, não o YAML final. IP, zona DNS, OCIDs e certificados: `local/README.md` (fora do git).

## Princípios

- Nenhum merge em `main` sem CI verde.
- CI não depende de Postgres nem Redis.
- Deploy é um passo separado, só com CI verde e secrets presentes.
- Repositório GitHub **privado** no início (`projeto-api`).
- Dá para desenvolver semanas só com CI, sem VPS. O deploy é o segundo marco, não o primeiro commit.

## CI (GitHub Actions)

O `rails new` gera `.github/workflows/ci.yml`. Ajustar, não substituir por um workflow de blog com Postgres.

Jobs esperados:

1. **scan** — Brakeman + bundler-audit (já costuma vir separado)
2. **lint** — RuboCop omakase
3. **test** — `bin/rails db:test:prepare` e `bin/rails test`
4. **system** (quando houver login) — `bin/rails test:system` com Chrome no runner

Gatilhos: `pull_request` e `push` para `main`.

Ruby: `ruby/setup-ruby` com `bundler-cache: true` e a versão de `.ruby-version`.

Não instalar serviços de banco. SQLite é arquivo local no runner.

Quando as views estáveis existirem, um job opcional `herb analyze app/views` pode falhar o PR em ERB inválido.

## CD (Kamal)

Novo workflow, por exemplo `.github/workflows/deploy.yml`:

- Começar só com `workflow_dispatch` (não deployar sem VPS / sem `/up` 200 no apex).
- Depois do healthcheck estável: `on: push` em `main`.
- `needs: ci` se unificar; senão o deploy assume que `main` só avança verde (branch protection)
- checkout, setup Ruby, setup SSH, `docker/setup-buildx` **linux/arm64**, login GHCR, `bin/kamal deploy`

Secrets do repositório:

| Secret | Uso |
| --- | --- |
| `RAILS_MASTER_KEY` | credentials de produção |
| `SSH_PRIVATE_KEY` | acesso ao VPS |
| `KAMAL_REGISTRY_PASSWORD` | em GHCR, o `GITHUB_TOKEN` com `packages: write` |
| origin cert / key | nomes que o `deploy.yml` esperar (Cloudflare Origin CA) |

Variáveis: IP do servidor em `config/deploy.yml` (não precisa ser secret se for IP público).

`deploy.yml` deve declarar:

- volume persistente para `storage/`
- `builder.arch: arm64`
- proxy SSL com origin cert, `forward_headers: true`, **sem** `host:` único

Sem o volume o SaaS multi-SQLite não sobrevive a um deploy.

## Proteção de branch

No GitHub, em `main`: exigir PR, exigir status check `test` (e lint). Você configura isso na UI na primeira task.

## O que o desenvolvedor faz no dia a dia

1. Branch a partir de `main`
2. PR
3. CI corre
4. Merge
5. (quando CD estiver ligado) Kamal publica

## App vazia em produção

Deploy válido na primeira vez:

- `/up` 200 no apex e em `admin.`
- página raiz Rails ou um layout daisyUI “em breve”
- HTTPS via Cloudflare (Full / Full strict)
- volume vazio, nenhum projeto

Isso demonstra o processo, não o produto.
