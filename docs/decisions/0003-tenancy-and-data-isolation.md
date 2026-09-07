# 0003. Multi-tenancy: um SQLite por organização

- Status: aceita
- Data: 2026-09-05
- Atualizado: 2026-09-05 (unidade = organização; plano de controle ≠ identidade do tenant — ADR 0013)

## Contexto

A plataforma é multi-tenant: uma instância Rails atende vários clientes. O isolamento precisa ser físico (arquivo SQLite distinto), alinhado à gem `activerecord-tenanted`, cujo “tenant” é a unidade de arquivo e, por padrão, o subdomínio.

Um tenant comercial tem **vários projetos**. Isolar por projeto multiplicaria arquivos e impediria o resolvedor padrão por host.

Cadastro e billing não pertencem ao SQLite do cliente. Identidade de quem usa o produto também não vive no portal — ver [ADR 0013](./0013-portal-admin-tenant-identity.md).

## Decisão

**Tenant (gem e arquivo SQLite) = organização.** Um tenant tem N projetos, todos no mesmo arquivo.

Dois schemas, dois papéis de banco:

1. **Plano de controle** (SQLite não tenantado, schema próprio): PlatformUser, staff, registro de tenants (slug → id), metadados da organização, `created_by_platform_user_id`, lugar futuro de planos e pagamentos. Não guarda projetos, catálogo, registros nem TenantUser.
2. **SQLite do tenant** (schema próprio, outro): TenantUser, projetos, catálogo, tabelas publicadas, registros, grupos/papéis, referências Active Storage.

**Projeto:** partição lógica dentro do tenant (`identifier` string único na organização). Não tem arquivo próprio. Tabelas geradas pelo usuário são prefixadas ou namespaced com o identifier do projeto para dois projetos poderem ter um modelo `orders`.

Resolvedor de tenant: **subdomínio**, com exceções. Apex, `www` e slugs reservados (`admin`, …) **não** ativam tenanted e **não** têm arquivo de cliente.

Criar organização (no portal) provisiona o arquivo (`create_tenant`), o schema interno do tenant, o seed `owners`/`owner` e o clone pontual de credencial. Criar projeto é um insert nesse banco, não um novo SQLite.

Jobs, cache e cable (Solid) permanecem em bancos da aplicação. Blobs de arquivo ficam no storage em disco (Active Storage), isolados por tenant, não no SQLite.

Cobrança futura: a organização no **plano de controle** é a entidade cobrável. Schema e Records não consultam gateway.

## Consequências

- Backup/restore de um tenant restaura **todos** os projetos e os TenantUsers da organização, não as contas do portal.
- Isolamento entre clientes é o arquivo. Isolamento entre projetos do mesmo cliente é identifier + prefixo de tabela + autorização.
- Isolamento portal vs produto é schema + host + cookie host-only.
- `activerecord-tenanted` casa com o subdomínio; o resolver precisa da lista de reservas.
- Postgres continua fora do v1.

## Fontes

- [GUIDE.md da activerecord-tenanted](https://github.com/basecamp/activerecord-tenanted/blob/main/GUIDE.md)
- [Multiple Databases with Active Record](https://guides.rubyonrails.org/active_record_multiple_databases.html)
- [Active Storage Overview](https://guides.rubyonrails.org/active_storage_overview.html)
