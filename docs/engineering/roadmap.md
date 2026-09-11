# Roadmap (alto nível)

Plataforma utilizável de ponta a ponta antes de polimento. Cada fatia: testes e PR em `develop` ([git-workflow.md](./git-workflow.md)).

Detalhe das tasks: [first-tasks.md](./first-tasks.md). Comportamento: [../product/functional-spec.md](../product/functional-spec.md). Fora do v1: [../product/out-of-scope.md](../product/out-of-scope.md).

Servidor: [../infrastructure/vps.md](../infrastructure/vps.md) — paralelo ao código; não bloqueia `conectar.localhost`.

## Agora (base)

| # | Fatia | Para quê |
| --- | --- | --- |
| 0 | Esqueleto Rails + git | App sobe, `/up` 200, spec em `docs/` |
| 1 | Engenharia | CI verde, Kamal preparado, CD no push em `main` quando houver `/up` |

Sem a 1, não misturar produto com “ainda não há CI”.

## Depois (produto, nesta ordem)

| # | Fatia | Resultado visível |
| --- | --- | --- |
| 2 | Casca + I18n | Marca em `docs/design/foundations.md`, casca em `docs/design/ui.md` + três layouts; UI em `en` e `pt-BR` |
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
