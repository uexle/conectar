# Roadmap

Plataforma utilizável de ponta a ponta antes de polimento. Cada fatia: testes e PR em `develop` ([infra.md](./infra.md)). Comportamento: [engineering.md](./engineering.md). Servidor: [setup.md](./setup.md) — paralelo ao código; não bloqueia `conectar.localhost`.

## Agora (base)

| # | Fatia | Para quê |
| --- | --- | --- |
| 0 | Esqueleto Rails + git | App sobe, `/up` 200, spec em `docs/` |
| 1 | Engenharia | CI verde, Kamal preparado, CD no push em `main` quando houver `/up` |

Sem a 1, não misturar produto com “ainda não há CI”.

## Depois (produto, nesta ordem)

| # | Fatia | Resultado visível |
| --- | --- | --- |
| 2 | Casca + I18n | [style.md](./style.md) + três layouts; UI em `en` e `pt-BR` |
| 3 | Portal | Cadastro, sessão `PlatformUser`, cookie só no apex; `admin.` só staff |
| 4 | Organização + tenant | Slug → SQLite próprio; owner clonado; login em `{slug}.conectar.localhost` |
| 5 | Projeto | `identifier` no path; flags JWT/Basic |
| 6 | Modelagem | Rascunho + publicação **aditiva**; atributo arquivo |
| 7 | CRUD web | Lista/criar/editar/apagar no Hotwire |
| 8 | API gerada | JWT e/ou Basic, TenantUser, sem cookie |
| 9 | RBAC além do owner | Grupos e papéis por projeto (v1 pode começar owner-only até aqui) |

OpenAPI só se ainda for barato depois da API. Cobrança, webhooks, SSO, N:N: fora.

## Prioridade (próximo PR)

1. Isolamento e identidade (3–4) antes de CRUD bonito.
2. Um projeto + um modelo publicados + um registro na UI **antes** de RBAC rico ou API.
3. API no mesmo contrato da UI, não um produto paralelo.
4. Nada de segundo VPS, Postgres ou Redis no v1.

## Critérios por fatia

**1 — Engenharia.** CI verde em PR para `develop`. VPS: SSH, iptables 80/443, origin cert, `bin/kamal setup`, DNS, `/up` 200 ([setup.md](./setup.md)). `config/deploy.yml`: volume `storage/`, registry local, `builder.arch: arm64` + remote na VM, origin cert, `hosts` apex + wildcard. Workflow de deploy em [infra.md](./infra.md). Env e secrets na environment `production`. Branch protection em `develop` (PR + `test`/`lint`). Máquina nova segue [setup.md](./setup.md) + `bin/setup` e sobe `bin/dev`.

**2 — Casca e I18n.** Marca e casca em [style.md](./style.md). Favicon e marcas em `public/brand/` e `_favicons.html.erb` — tema do sistema. Não trocar o símbolo. daisyUI no CSS de entrada. `default_locale = :en`, `available_locales` `en` e `pt-BR`, strings via `t()`. Layouts por host (podem ser stubs) em `conectar.localhost` / `admin.conectar.localhost` / `{slug}.conectar.localhost`. Página raiz do apex decente; `admin` e um slug de exemplo não caem no mesmo layout.

**3 — Identidade do portal.** Autenticação untenanted (`PlatformUser`) em `conectar.localhost` / apex. Cadastro, login, logout, reset de senha **do portal**. Cookie host-only (teste: cookie do apex rejeitado num subdomínio). Staff: flag/papel; host `admin.conectar.localhost` exige staff (UI pode ser placeholder).

**4 — Organização, tenant e clone do owner.** Gem `activerecord-tenanted`. `database.yml` untenanted + primary tenanted. Lista de slugs reservados; `admin` não chama `create_tenant`. Criar organização = registry + `create_tenant` + seed `owners`/`owner` + TenantUser com digest copiado. Login TenantUser em `{slug}.conectar.localhost`. Testes: org A não lê o SQLite de B; PlatformUser não autentica o tenant; senha alterada no portal não altera o tenant.

**5 — Projeto no banco do tenant.** `identifier` string (único no tenant). Flags de API JWT/Basic (padrão: os dois). Tenant owner já tem acesso; criador que não é owner ganha owner do projeto. Dois projetos na mesma org, identifiers distintos. URL usa identifier, não id numérico.

**6+ — Schema, arquivos, registros, API, RBAC.** Seguir [engineering.md](./engineering.md). Sem webhooks.
