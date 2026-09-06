# Isolamento de dados

## Níveis

1. **Processo compartilhado** — uma app Rails, três hosts.
2. **Organização (tenant)** — arquivo SQLite distinto + prefixo de blobs no storage. Isolamento entre clientes.
3. **Projeto** — partição lógica no mesmo arquivo (`identifier`, prefixo de tabela, RBAC).
4. **Identidade** — PlatformUser e TenantUser em schemas e bancos diferentes. Isolamento entre portal e produto, e entre um tenant e outro.

## Regras

- Query de negócio do tenant exige `current_tenant` (a gem deve falhar se faltar).
- Apex (`app.com`) e `admin.app.com` **nunca** ativam o middleware tenanted.
- Slugs reservados (`admin`, `www`, …) nunca viram arquivo SQLite.
- Id numérico de registro não é único na plataforma. URLs levam host (slug) + identifier de projeto.
- Cache, jobs e GlobalID carregam o tenant (gem). Teste deve falhar se um job vazar para outro tenant.
- Backup: copiar o SQLite do tenant restaura a organização **de produto** (projetos, TenantUsers, senhas do tenant). Não restaura o portal.
- Restore do plano de controle restaura PlatformUsers, registry e billing; **não** reescreve os SQLite dos tenants.

## Plano de controle

Schema **diferente** do tenant. Fora do tenanted. O que existe *antes* do tenant ou *entre* tenants:

- PlatformUser e sessões do portal/admin
- Registro slug → tenant, metadados da org, `created_by_platform_user_id`
- Staff
- Cobrança futura (planos, pagamentos), presa à organização

Não guarda: projetos, catálogo, registros, grupos/papéis do produto, TenantUser.

O `password_digest` do portal **não** é a senha de login do tenant depois do clone. Na criação, uma **cópia** vai para o TenantUser; a partir daí cada banco tem o seu hash.

## Arquivos (conceitual)

```
storage/
  untenanted.sqlite3          # plano de controle
  tenants/<org-tenant-id>/main.sqlite3
  tenants/<org-tenant-id>/    # blobs Active Storage, isolados
  cache, queue, cable (Solid)
```

Path exato: `database.yml` + GUIDE da gem + config do Active Storage.
