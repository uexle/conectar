# Roadmap (alto nível)

Ordem de valor: **plataforma utilizável de ponta a ponta** antes de polimento. Cada fatia fecha com testes e PR pequeno. Deploy na VPS é paralelo quando houver máquina — não bloqueia o desenvolvimento em `lvh.me`.

Detalhe das primeiras tasks: [first-tasks.md](./first-tasks.md). Comportamento: [../product/functional-spec.md](../product/functional-spec.md). Fora do v1: [../product/out-of-scope.md](../product/out-of-scope.md).

## Agora (base)

| # | Fatia | Para quê |
| --- | --- | --- |
| 0 | Esqueleto Rails + git | App sobe, `/up` 200, spec em `docs/` |
| 1 | Engenharia | `bin/setup`, CI verde, Kamal preparado (`arm64`, volume, deploy manual) |

Sem a 1, não misturar produto com “ainda não há CI”.

## Depois (produto, nesta ordem)

| # | Fatia | Resultado visível |
| --- | --- | --- |
| 2 | Casca + I18n | Três layouts (portal / admin / tenant); UI em inglês |
| 3 | Portal | Cadastro, sessão `PlatformUser`, cookie só no apex; `admin.` só staff |
| 4 | Organização + tenant | Slug → SQLite próprio; owner clonado; login em `{slug}.lvh.me` |
| 5 | Projeto | `identifier` no path; flags JWT/Basic |
| 6 | Modelagem | Rascunho + publicação **aditiva**; atributo arquivo |
| 7 | CRUD web | Lista/criar/editar/apagar no Hotwire |
| 8 | API gerada | JWT e/ou Basic, TenantUser, sem cookie |
| 9 | RBAC além do owner | Grupos e papéis por projeto (v1 pode começar owner-only até aqui) |

OpenAPI só se ainda for barato depois da API. Cobrança, webhooks, SSO, N:N: fora.

## Produção (quando a VM existir)

Não é fatia de produto. Resumo no [README](../../README.md). IDs, DNS e certificado: `local/README.md` nesta máquina (fora do git).

1. VM Ampere + firewall 80/443
2. Origin cert Cloudflare + DNS apex/wildcard
3. Secrets no GitHub + primeiro `kamal deploy` (`workflow_dispatch`)
4. `/up` 200 no apex → aí ligar deploy automático em `main`

Pode acontecer a qualquer momento depois da fatia 1. App vazia em produção é válida.

## Prioridade (como decidir o próximo PR)

1. Isolamento e identidade (3–4) antes de CRUD bonito.
2. Um projeto + um modelo publicados + um registro na UI **antes** de RBAC rico ou API.
3. API no mesmo contrato da UI, não um produto paralelo.
4. Nada de segundo VPS, Postgres ou Redis no v1.
