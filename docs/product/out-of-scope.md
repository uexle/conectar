# Fora de escopo (v1)

Não entra no caminho crítico. Itens marcados como **gancho** devem permanecer fáceis de acrescentar.

- Cobrança, planos, trial, gateway, páginas de pricing (**gancho:** org no plano de controle; domínio `Billing`; cadastro vira compra no portal)
- Sincronizar senha/e-mail entre portal e tenant depois do clone na criação
- Identidade única portal ↔ tenant (SSO entre `app.com` e `{slug}.app.com`)
- SSO, OAuth, SAML, 2FA (**gancho:** emissão de Session **por superfície** — portal e tenant são stacks distintas)
- Convite de PlatformUser como “membro da org” para usar o produto (o produto só conhece TenantUser)
- Webhooks HTTP de saída (**fora**, sem gancho: [ADR 0015](../decisions/0015-no-outbound-webhooks.md))
- OpenAPI (**desejável**, não prioridade)
- HATEOAS
- GraphQL, gRPC, SQL arbitrário na API
- Banco compartilhado com `tenant_id` entre clientes
- Postgres/MySQL como datastore do tenant
- Redis/Sidekiq (ADR 0008)
- Packwerk, engines, microsserviços
- Construtor de telas além do CRUD
- Relacionamento N:N (**gancho:** tipo no catálogo)
- Mudança destrutiva de schema
- Multi-região / vários hosts web compartilhando SQLite
- White-label / domínio customizado além do subdomínio (hosts fixos: apex, `admin`, `{slug}`)
- App mobile nativo
- Colaboração simultânea (presença / CRDT)
