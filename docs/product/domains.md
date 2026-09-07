# Domínios do monolito

Namespaces no código; não são gems no início ([ADR 0004](../decisions/0004-modular-monolith.md)).

```
Platform          PlatformUser, sessão do portal, staff, mailers do apex/admin
Organizations     registro no plano de controle, slug, metadados, provisionamento
                  (create_tenant + seed + clone de credencial)
Access            TenantUser, sessão do tenant, grupos/papéis, verificação
Projects          ciclo de vida do projeto (identifier) e flags JWT/Basic da API
Schema            catálogo, atributos, relações, publicação (DDL aditivo)
Records           CRUD genérico (UI) + anexos Active Storage
GeneratedApi      superfície REST (TenantUser: JWT e/ou Basic; sem webhooks)
Billing           vazio no v1; futuro gateway no plano de controle, preso à org
Web               layouts por host, I18n, daisyUI (casca)
```

## Dependências

- `Web` chama os outros; não guarda regra de negócio. Escolhe layout pelo host.
- `GeneratedApi` e `Records` usam `Schema` e `Access`. Não conhecem `Platform`.
- `Organizations` usa o tenant da gem (`create_tenant`) e chama `Access` só **dentro** do contexto do tenant novo (seed + clone). Não copia PlatformUser por FK.
- `Schema` não chama `GeneratedApi`.
- `Platform` não consulta tabelas de negócio do tenant. Não autentica `{slug}.app.com`.
- `Access` não lê a tabela de PlatformUser. Reset de senha do tenant não usa a sessão do portal.
- `Billing` (quando existir) mora no plano de controle e pode recusar provisionar ou “criar projeto”; Records não importa o gateway.

## Dados

| Domínio | Onde persiste |
| --- | --- |
| Platform, Organizations (registry/metadados), Billing futuro | SQLite do plano de controle (schema próprio) |
| Access, Projects, Schema, Records | SQLite do tenant (schema próprio, outro) |
| Blobs de arquivo | Active Storage (disco), referência no tenant |
| Solid Queue/Cache/Cable | SQLite da app |

Não há tabela de membership produto no plano de controle. O vínculo “este PlatformUser criou esta org” é metadado de Organizations (`created_by_platform_user_id`), não login no tenant.
