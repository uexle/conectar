# Primeiras tasks (esqueleto Rails já existe)

Ordem intencional. Não pular a 1. Visão: [roadmap.md](./roadmap.md). PRs para `develop`: [git-workflow.md](./git-workflow.md). Hosts locais: [ADR 0016](../decisions/0016-development-apex-conectar-localhost.md).

## Task 1 — Engenharia

- CI verde em PR para `develop`
- VPS: [../infrastructure/vps.md](../infrastructure/vps.md) — SSH, iptables 80/443, origin cert, `bin/kamal setup`, DNS, `/up` 200
- `config/deploy.yml`: volume `storage/`, registry local, `builder.arch: arm64` + remote na VM, origin cert, `hosts` apex + wildcard
- Workflow de deploy: [cicd.md](./cicd.md) (`workflow_dispatch` e push em `main`)
- Env e secrets: environment `production` no GitHub; [`.env.example`](../../.env.example) só lista os nomes
- Branch protection em `develop` (PR + `test`/`lint`)

Critério: máquina nova segue [development-environment.md](./development-environment.md) + `bin/setup` e sobe `bin/dev`.

## Task 2 — Casca visual e I18n

- Marca (só identidade) em [../design/foundations.md](../design/foundations.md); casca e componentes em [../design/ui.md](../design/ui.md)
- Favicon e marcas já na app (`public/`, `app/assets/images/brand/`, `_favicons.html.erb`) — tema do sistema. Não trocar o símbolo
- daisyUI no CSS de entrada, tema light/dark do sistema (ADR 0007)
- `default_locale = :en`, `available_locales` `en` e `pt-BR`, strings via `t()`
- layouts por host: portal, admin, tenant (podem ser stubs) em `conectar.localhost` / `admin.conectar.localhost` / `{slug}.conectar.localhost`
- página raiz do apex decente; `admin` e um slug de exemplo não caem no mesmo layout

## Task 3 — Identidade do portal

- autenticação untenanted (`PlatformUser`) em `conectar.localhost` / apex
- cadastro, login, logout, reset de senha **do portal**
- cookie host-only (teste: cookie do apex rejeitado num subdomínio)
- staff: flag/papel; host `admin.conectar.localhost` exige staff (UI pode ser placeholder)

## Task 4 — Organização, tenant e clone do owner

- gem `activerecord-tenanted`
- `database.yml` untenanted + primary tenanted
- lista de slugs reservados; `admin` não chama `create_tenant`
- criar organização = registry no plano de controle + `create_tenant` + seed `owners`/`owner` + TenantUser com digest copiado
- login TenantUser em `{slug}.conectar.localhost`
- testes: org A não lê o SQLite de B; PlatformUser não autentica o tenant; senha alterada no portal não altera o tenant

## Task 5 — Projeto no banco do tenant

- projeto com `identifier` string (único no tenant)
- flags de API JWT/Basic (padrão: os dois)
- tenant owner já tem acesso; criador que não é owner ganha owner do projeto
- dois projetos na mesma org, identifiers distintos
- testes: URL usa identifier, não id numérico

## Task 6+ — Schema, arquivos, registros, API, RBAC

Seguir [../product/functional-spec.md](../product/functional-spec.md). API: [ADR 0014](../decisions/0014-generated-api-authentication.md). Sem webhooks.
