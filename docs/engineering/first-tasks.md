# Primeiras tasks (esqueleto Rails já existe)

Ordem intencional. Não pular a 1. Visão geral: [roadmap.md](./roadmap.md).

## Task 1 — Engenharia: clone-and-go + CI/CD

Entregáveis:

- `bin/setup` idempotente (bundle, db:prepare, avisos de master.key)
- README do repositório apontando para `docs/` e para como rodar
- `.vscode/extensions.json` (Ruby LSP, Herb, Tailwind)
- CI GitHub Actions verde no PR de amostra
- `config/deploy.yml` com volume de `storage/`, imagem GHCR, `builder.arch: arm64`, origin cert (não Let's Encrypt wildcard)
- Workflow de deploy em `workflow_dispatch` (auto em `main` só com `/up` 200 no apex)
- Lista de secrets no README da app (sem valores); preenchimento e IP: `local/README.md` (fora do git)
- Branch protection mínima

Critério: um desenvolvedor em máquina nova segue [development-environment.md](./development-environment.md) + `bin/setup` e sobe `bin/dev`. Um PR de mudança trivial (texto) passa no CI.

## Task 2 — Casca visual e I18n

- daisyUI no CSS de entrada (ADR 0007)
- `default_locale = :en` e strings via `t()`
- layouts por host: portal, admin, tenant (podem ser stubs)
- página raiz do apex decente; `admin` e um slug de exemplo não caem no mesmo layout

## Task 3 — Identidade do portal

- autenticação untenanted (`PlatformUser`) em `lvh.me` / apex
- cadastro, login, logout, reset de senha **do portal**
- cookie host-only (teste: cookie do apex rejeitado num subdomínio)
- staff: flag/papel; host `admin.lvh.me` exige staff (UI pode ser placeholder)

## Task 4 — Organização, tenant e clone do owner

- gem `activerecord-tenanted`
- `database.yml` untenanted + primary tenanted
- lista de slugs reservados; `admin` não chama `create_tenant`
- criar organização = registry no plano de controle + `create_tenant` + seed `owners`/`owner` + TenantUser com digest copiado
- login TenantUser em `{slug}.lvh.me`
- testes: org A não lê o SQLite de B; PlatformUser não autentica o tenant; senha alterada no portal não altera o tenant

## Task 5 — Projeto no banco do tenant

- projeto com `identifier` string (único no tenant)
- flags de API JWT/Basic (padrão: os dois)
- tenant owner já tem acesso; criador que não é owner ganha owner do projeto
- dois projetos na mesma org, identifiers distintos
- testes: URL usa identifier, não id numérico

## Task 6+ — Schema, arquivos, registros, API, RBAC

Seguir as fatias em [../product/functional-spec.md](../product/functional-spec.md). OpenAPI só se ainda for barato. API: JWT e Basic por projeto ([ADR 0014](../decisions/0014-generated-api-authentication.md)). Sem webhooks.

Cada fatia: teste primeiro ou junto, PR pequeno, sem misturar infra com produto.
