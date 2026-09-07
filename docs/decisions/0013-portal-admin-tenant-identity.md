# 0013. Portal, admin, tenant e identidades separadas

- Status: aceita
- Data: 2026-09-05

## Contexto

Há dois caminhos reais de acesso: quem **compra/cadastra** a organização e quem **usa** o produto no subdomínio. Misturar essas pessoas num único `User` acopla billing, convites internos e isolamento de tenant. O cadastro na landing precisa criar o tenant e, ao mesmo tempo, um usuário *dentro* do SQLite novo para o comprador entrar em `{slug}.app.com`.

## Decisão

Um monolito, **três hosts**, **dois bancos de identidade**.

### Hosts

| Host | Superfície | Banco |
| --- | --- | --- |
| `app.com` (apex; `www` redireciona para o apex) | Portal: landing, cadastro/compra futura, “minhas organizações”, metadados do tenant | Plano de controle |
| `admin.app.com` | Staff da plataforma: orgs, metadados, planos e pagamentos (gancho) | Plano de controle |
| `{slug}.app.com` | Aplicação do cliente: projetos, modelos, registros, RBAC, API gerada | SQLite daquele tenant |

`admin` é slug **reservado**. Não é tenant. O resolvedor da gem ignora apex, `www` e a lista de reservas.

Outros reservas iniciais: `www`, `admin`, `app`, `api`, `mail`, `status`, `support`, `help`, `docs`, `static`, `assets`, `cdn`, `pages`, `raspberry`.

Slug do tenant: único na plataforma, só `[a-z0-9]`, comprimento limitado (**3–32** até haver motivo para mudar). No cadastro o usuário informa esse identificador (nome da organização na URL). Nome de exibição pode coincidir ou ser editado depois nos metadados.

### Identidades (não são o mesmo usuário)

**Portal (`app.com`)** — `PlatformUser` no plano de controle. E-mail/senha. Possui organizações (metadados, status, billing futuro). Não autentica em `{slug}.app.com`.

**Staff (`admin.app.com`)** — também no plano de controle, papel de staff (flag ou papel próprio). Não é tenant owner.

**Tenant (`{slug}.app.com`)** — `TenantUser` no SQLite do tenant. Sessão, grupos e papéis só existem ali. Quem é convidado no tenant **não** ganha conta no portal.

Cookie de sessão é **host-only** (sem `Domain=.app.com`). Sessão do portal não vale no tenant e um tenant não vê o cookie do outro.

### Cadastro (v1: grátis; depois: compra)

No portal, um visitante informa e-mail, senha e o identifier da organização. Em uma transação de provisionamento:

1. Cria `PlatformUser` (se o e-mail ainda não existir no portal).
2. Cria o registro de organização no plano de controle (slug, dono do portal, metadados).
3. Cria o arquivo SQLite (`create_tenant`) e o schema interno do tenant.
4. Semeia grupo `owners`, papel `owner` com `manage` em `*` (acesso total naquele tenant).
5. Cria um `TenantUser` com o **mesmo e-mail** e uma **cópia do `password_digest` naquele instante**, coloca-o no grupo `owners`.

O passo 5 existe só para o comprador conseguir entrar no ambiente novo. Não há FK do `TenantUser` para o `PlatformUser` (bancos diferentes). No plano de controle, a organização guarda `created_by_platform_user_id` para o portal e para o admin.

Senha depois **diverge**: trocar senha em `app.com` não altera `{slug}.app.com`, e o inverso também não. Reset de senha é um fluxo por host. Se o mesmo portal criar uma segunda organização, o tenant novo recebe um owner com o digest **atual** do portal naquele momento.

### Login

- Já tem tenant → `{slug}.app.com` / login (TenantUser).
- Comprar ou gerir organizações → `app.com`.
- Operar a plataforma → `admin.app.com`.

API gerada autentica **TenantUser** (JWT e/ou Basic, [ADR 0014](./0014-generated-api-authentication.md)), nunca PlatformUser.

### Autorização

- Portal: o PlatformUser só vê organizações que possui.
- Admin: staff vê todas as orgs, metadados, e o futuro Billing.
- Tenant: grupo `owners` + papel `owner` no seed; demais usuários via grupos/papéis (ainda aditivo, por recurso de modelo / `schema` / `*`). Owners do tenant administram convites **dentro** do tenant.

## Consequências

- Dois geradores/fluxos de autenticação (ou um concern compartilhado e duas tabelas `users` / `sessions`). Constraints de rota por host.
- Dois schemas SQLite: migrações do plano de controle nunca criam `projects` / catálogo; migrações do tenant nunca criam billing.
- Mailers com URL do host certo (portal vs tenant vs admin).
- Provisionamento é atômico ou com status + retry: registry sem arquivo, ou arquivo sem owner, é estado inválido.
- Unicidade de e-mail é por armazenamento, não global.
- Testes obrigatórios: cookie do portal rejeitado em `{slug}`; staff `admin` não cai no middleware tenanted; slug `admin` não provisiona SQLite; PlatformUser não obtém token da API gerada.
- Billing futuro mora só no plano de controle, preso à organização, nunca no SQLite do cliente.
- Restore de backup não mistura identidades (tenant ≠ portal).
- Wildcard DNS entrega `admin` e slugs de cliente no mesmo padrão; a distinção é na app.

## Fontes

- [Rails security guide](https://guides.rubyonrails.org/security.html) (cookies, CSRF)
- [GUIDE.md da activerecord-tenanted](https://github.com/basecamp/activerecord-tenanted/blob/main/GUIDE.md) (tenant resolver)
- [Action Mailer](https://guides.rubyonrails.org/action_mailer_basics.html) (`default_url_options` por host)
