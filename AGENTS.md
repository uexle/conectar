# AGENTS.md

Instruções para agentes de código neste repositório. Humanos: [README.md](./README.md). Docs (mapa e quando atualizar): [docs/README.md](./docs/README.md).

## Projeto

SaaS Rails 8 (Hotwire + SQLite por organização), nome interno `projeto-api`, marca **conectar**. Três hosts: portal (`app.com` / `conectar.localhost`), admin (`admin.*`), tenant (`{slug}.*`). Não inventar stack, host, identidade ou feature fora dos docs canônicos.

## Comandos

```bash
bin/setup --skip-server   # primeira vez (liga hooks em .githooks)
bin/dev                   # server
bin/rails test            # testes
bin/rails test:system     # sempre antes da PR, inclusive só de docs; o CI corre; o pre-push não
bin/rubocop               # lint Ruby
bin/herb analyze          # HTML+ERB
```

Portal: http://conectar.localhost:3000 · Admin: http://admin.conectar.localhost:3000 · Tenant exemplo: http://acme.conectar.localhost:3000 · Health: http://localhost:3000/up

## Onde está a verdade

| Precisa de | Leia |
| --- | --- |
| Visão, stack, glossário | [docs/architecture/overview.md](./docs/architecture/overview.md) |
| Hosts, módulos, Authorization | [docs/architecture/hosts-and-modules.md](./docs/architecture/hosts-and-modules.md) |
| Comportamento, URLs, API, testes exigidos | [docs/product/behavior.md](./docs/product/behavior.md) |
| Checkpoint atual | [docs/product/roadmap.md](./docs/product/roadmap.md) |
| Convenções Ruby/Rails | [docs/reference/rails.md](./docs/reference/rails.md) |
| Como escrever testes | [docs/reference/testing.md](./docs/reference/testing.md) |
| Marca / casca | [docs/reference/style.md](./docs/reference/style.md) |
| Views HTML (daisyUI) | skill `.cursor/skills/daisyui/` |
| Git, CI, Kamal, commits, PRs | [docs/guides/infra.md](./docs/guides/infra.md) |
| Deploy (develop → produção) | skill `.cursor/skills/deploy/` |
| Setup | [docs/guides/setup.md](./docs/guides/setup.md) |
| Coleção Postman da API | [postman/](./postman/) |
| Esteira de agentes (fila, estados, skills) | [.agents/README.md](./.agents/README.md) · [docs/guides/agents.md](./docs/guides/agents.md) |

Carregue o doc **relevante ao checkpoint ou domínio** da tarefa — não a árvore inteira.

Trabalho de produto na esteira: uma GitHub Issue `belt` (spec e estado **fora** do git), uma etapa por sessão (`/belt` puxa o próximo). Ajuste pontual fora da fila ainda obedece às rules; se for mais do que isso, `/belt-intake`. Validar uma PR sem issue `belt`: critérios de `belt-review` **sem** claim nem `/belt`. PR de uma issue: **`Closes #n`** no corpo. Merge para `develop`: tu autorizas (Approve, `merge:ok`, ou merge teu); o bot orquestra e põe `status:done`. No fecho apaga worktree e branch da demanda (nunca `develop` / `deploy` / `main`). Com a esteira parada, o merge no GitHub não chega: falta `finalize`. Devolver da revisão humana: Request changes, label `revise`, ou comentário `revise` no GitHub — o chat da implementação não devolve a issue. Aprendizado em lote: `/belt-learn` (label `learn:pending`), não no loop.

Cada endpoint `/api` novo entra na coleção Postman **na mesma fatia** (pastas = recurso; variáveis no environment local).

## Restrições duras

- Não inventar Postgres, Redis, Sidekiq, Devise, Node/`package.json`, SPA, GraphQL, webhooks de saída, nem quarto host `dashboard.` no v1.
- Não inventar cor, tipo, raio, ícone ou chrome fora de `docs/reference/style.md`. Logos só em `public/brand/`.
- UI: daisyUI 5 standalone; botão padrão neutro (`bg-base-content`); `btn-primary` só quando pedido. Sem Node.
- Segredos: credentials ou env. Nunca commitir `config/master.key`, `.env` real, PEMs de produção.
- Código: RuboCop omakase; na dúvida, Rails Guides oficiais (não blogs SPA).

## Git, commits e PRs (sempre)

Detalhe canônico: [docs/guides/infra.md](./docs/guides/infra.md) (secções Git / Labels / Corpo / Commits).

- Branch a partir de `develop` (`feat/…`, `fix/…`, `chore/…`).
- PR de trabalho **sempre** para `develop`. Nunca `git push` para `main` (direto ou `--force`). Não commitar direto em `main` nem `deploy`.
- Commits: [Conventional Commits](https://www.conventionalcommits.org/), inglês, imperativo, sem ponto final. Tipos: `feat`, `fix`, `chore`, `docs`, `ci`, `test`, `refactor`, `style`. Um assunto por commit e por PR.
- PR: título em inglês (verbo no início: `Add`, `Fix`, `Update`, `Remove`). Corpo em português no template [`.github/PULL_REQUEST_TEMPLATE.md`](./.github/PULL_REQUEST_TEMPLATE.md) (Why / What / Check / Notes). Label de tipo + assignee do autor **na criação** (`gh pr create --label … --assignee @me`).
- Labels de trabalho: `enhancement`, `bug`, `documentation`, `dependencies`, `github_actions`, `ruby`, `accessibility`.

## Manutenção de docs

Siga a secção “Quando atualizar” em [docs/README.md](./docs/README.md). PR de feature **não** atualiza docs só porque o código mudou — só se mudar intenção, contrato, restrição ou estado do roadmap.

## Segurança

Não ler nem expor secrets do ambiente do usuário. Não logar `password_digest`, JWT nem header `Authorization`.

## Cursor Cloud specific instructions

- Ruby 4.0.6, Bundler 2.7.2, Foreman, SQLite, libvips, and Google Chrome are already on the image. `bin/setup --skip-server` then `bin/rails tailwindcss:build` refreshes gems, SQLite, and CSS. Both are safe to run again.
- Development and `bin/rails test` do not need `config/master.key`. Do not generate or commit one.
- The environment start script runs `bin/dev` on port 3000 (Puma and the Tailwind watcher). If `http://127.0.0.1:3000/up` is already 200, do not start a second server.
- `/etc/hosts` maps `conectar.localhost`, `admin.conectar.localhost`, and `acme.conectar.localhost` to `127.0.0.1`. A tenant host returns 404 until that organization exists. System tests use headless Chrome (`google-chrome`).
