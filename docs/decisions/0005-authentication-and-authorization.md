# 0005. Autenticação e autorização

- Status: aceita
- Data: 2026-09-05
- Atualizado: 2026-09-05 (API JWT + Basic — ADR 0014)

## Contexto

Três superfícies HTML (portal, admin, tenant) e uma API REST no host do tenant. Misturar comprador e usuário do produto num único `User` acopla billing, convites e isolamento. Cadastro público no v1 cria o tenant e um owner **interno**. SSO e 2FA ficam para depois, **por superfície**.

## Decisão

Complemento normativo: [ADR 0013](./0013-portal-admin-tenant-identity.md) (identidades) e [ADR 0014](./0014-generated-api-authentication.md) (API).

### Autenticação

Dois geradores (ou um concern e duas tabelas): `PlatformUser` + sessões no plano de controle; `TenantUser` + sessões no SQLite do tenant.

- **Web portal / admin:** `has_secure_password`, sessão em tabela untenanted, cookie **host-only**. Reset de senha com URL do apex ou `admin.`.
- **Web tenant:** o mesmo padrão, tabela tenantada, cookie **host-only** daquele `{slug}`. Reset com URL do tenant.
- **API gerada:** JWT e/ou HTTP Basic, **configuráveis por projeto**, sempre com e-mail/senha do TenantUser. Sem cookie. Sem esses esquemas na UI. Sem PlatformUser. Detalhe no ADR 0014.
- Cookie **sem** `Domain` de eTLD compartilhado. Sessão do portal é inválida no tenant e entre slugs.
- Clone na criação do tenant: mesmo e-mail, cópia do `password_digest`. Depois as senhas divergem. Não sincronizar.

Ganchos futuros (não implementar agora):

- **SSO:** outro provedor só *cria a Session daquela superfície* (portal ou tenant). Não espalhar `authenticate_by` nos controllers de produto.
- **2FA:** desafio *antes* de gravar a sessão definitiva, em cada superfície que precisar.

### Autorização

**Portal:** PlatformUser vê só as orgs que criou. Não autoriza o produto.

**Admin:** staff vê todas as orgs e o futuro Billing.

**Tenant:**

- Seed: grupo `owners`, papel `owner`, `manage` em `*` (tenant inteiro).
- Demais TenantUsers: grupos e papéis no SQLite do tenant; permissão `(recurso, ação)` — recurso = identifier do modelo, `*` ou `schema`; ação = `read | create | update | delete` (`manage` = as quatro). União libera. Sem deny explícito.
- UI e API usam o mesmo verificador.
- Ao criar projeto, o criador que não é tenant owner recebe `owner` do projeto com `manage` em `*`.

Não há membership de produto no plano de controle.

## Consequências

- Backup do tenant leva RBAC e senhas de TenantUser junto; não leva PlatformUser.
- Apagar PlatformUser não apaga TenantUser (sem FK). Regra de “e-mail órfão no portal” é operacional, depois.
- JWT: TTL curto; revogação imediata fora do v1. Basic: revalida a cada request.
- Testes obrigatórios de cookie entre hosts, slug `admin`, e os dois esquemas da API (ADR 0014).

## Fontes

- [Rails security guide](https://guides.rubyonrails.org/security.html)
- Rails 8 authentication generator
- [OWASP API Security Top 10](https://owasp.org/API-Security/)
