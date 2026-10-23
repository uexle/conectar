# Núcleo (sempre)

Seguir [AGENTS.md](AGENTS.md). Índice e política de docs: [docs/README.md](docs/README.md). Como documentar: [docs/guides/documentation.md](docs/guides/documentation.md).

## Não inventar

- Stack, host, identidade ou feature fora de [docs/architecture/](docs/architecture/) e [docs/product/](docs/product/).
- Cor, tipo, raio, ícone ou chrome fora de [docs/reference/style.md](docs/reference/style.md) (views de hoje: [legacy-shell.md](docs/reference/legacy-shell.md)). Logos só em `public/brand/`.
- Postgres, Redis, Sidekiq, Devise, Node/`package.json`, SPA, GraphQL, webhooks de saída no v1.

## Git, commits e PRs

Canónico: [docs/guides/infra.md](docs/guides/infra.md).

- PRs de trabalho → `develop`. Nunca `git push` para `main`. Não commitar em `main` nem `deploy`.
- Commits: Conventional Commits, inglês, imperativo, sem ponto final (`feat`, `fix`, `chore`, `docs`, `ci`, `test`, `refactor`, `style`).
- PR: título em inglês; corpo em português no template `.github/PULL_REQUEST_TEMPLATE.md` (Why / What / Check / Notes); label + assignee na criação.

## Docs

Actualizar docs só conforme [docs/README.md](docs/README.md) e [docs/guides/documentation.md](docs/guides/documentation.md) — não a cada PR de implementação alinhada à spec.

Esteira (issues GitHub `belt`; o dono fala com um líder que despacha uma etapa por trabalhador): [.agents/README.md](.agents/README.md) · playbook [.agents/playbooks/belt-lead.md](.agents/playbooks/belt-lead.md).
