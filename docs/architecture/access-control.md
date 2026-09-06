# Controle de acesso

Três superfícies, dois armazenamentos de identidade. Detalhe: [identity-and-hosts.md](./identity-and-hosts.md), [ADR 0013](../decisions/0013-portal-admin-tenant-identity.md).

## Portal (`app.com`) — plano de controle

- PlatformUser autenticado só vê organizações em que é `created_by` (v1: um dono de metadados por org).
- Pode criar outra organização (novo provisionamento).
- Não autoriza CRUD de registros nem API gerada.

## Admin (`admin.app.com`) — plano de controle

- Só PlatformUser com papel de staff.
- Vê todas as orgs, metadados, e o futuro Billing.
- Não usa o RBAC do tenant.

## Tenant (`{slug}.app.com`) — SQLite do tenant

Seed:

- Grupo `owners`, papel `owner`, permissão `manage` em `*` — **tenant inteiro** (todos os projetos, schema, convites, CRUD).

Colaboradores:

```
TenantUser ──┬── Papéis ──── Permissões (recurso × ação)
             │
             └── Grupos ── Papéis ──── Permissões
```

- Recurso: identifier do modelo, `*` ou `schema` (escopo de projeto, salvo o tenant owner).
- Ação: `read | create | update | delete` (`manage` = as quatro).
- União libera. Sem deny explícito.

Exemplos: papel `reader` = `(*, read)`; papel `orders_editor` = `(orders, manage)`.

A UI esconde ações; API e POST direto ainda passam no servidor.

Não há anel “membro da organização” no plano de controle para entrar no produto. Convite é criar TenantUser neste banco.

## Superfícies

| Superfície | Autenticação | Autorização |
| --- | --- | --- |
| HTML portal | cookie host-only, PlatformUser | dono da org no registry |
| HTML admin | cookie host-only, staff | papel staff |
| HTML tenant | cookie host-only, TenantUser | owners + RBAC do projeto |
| API gerada | JWT e/ou Basic (por projeto; ADR 0014) | TenantUser + RBAC do projeto |

Sessão do portal apresentada em `{slug}.app.com` → não autenticado (401/redirect). Cookie HTML não autentica `/api`. PlatformUser não obtém JWT nem passa em Basic.

Autenticado no tenant sem permissão no projeto → 403. Modelo inexistente para quem tem acesso → 404.
