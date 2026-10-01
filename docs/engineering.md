# Engenharia

O que a plataforma é, o que constrói e as decisões que valem até o fim do v1. Deploy, git e VPS: [infra.md](./infra.md). Primeira vez local ou em produção: [setup.md](./setup.md). Código Ruby/Rails: [rails.md](./rails.md). Estilo: [style.md](./style.md). Roadmap: [roadmap.md](./roadmap.md). Diagramas: [diagrams/](./diagrams/).

Na spec, `app.com` é o placeholder dos três hosts. Dev: `conectar.localhost`. Produção: `$APP_HOST`.

## Visão

SaaS em que uma organização (tenant) modela dados no navegador, publica esses modelos como tabelas no SQLite do tenant — particionadas por projeto — e gerencia registros pela UI e por uma API REST gerada, com controle de acesso por papéis.

CRUD de API ainda é trabalho repetitivo. Geradores estáticos exigem novo ciclo a cada mudança de modelo. Equipes pequenas precisam de backend utilizável, isolamento entre clientes e permissões explícitas.

Dois caminhos de acesso:

1. **Novo cliente** — landing em `app.com` → cadastro (Platform::User: nome, sobrenome, e-mail, senha) → dashboard no mesmo host → escolhe o plano livre → cria **o** ambiente (nome + slug) → a plataforma provisiona o SQLite e um Organizations::User *owner* clonando os dados básicos do portal → o dashboard oferece o link para `{slug}.app.com` (nova aba).
2. **Tenant já existente** — login direto em `{slug}.app.com` (Organizations::User). Colegas convidados ou criados no tenant não passam pelo portal.

No ambiente do tenant o usuário define projetos, entidades/atributos/relações, publica o modelo e imediatamente lista/cria/edita/exclui registros na UI (`en` e `pt-BR`) e na API REST (JWT e/ou HTTP Basic, credenciais do Organizations::User), restringe ações via usuários, grupos e papéis (permissão aditiva, negada por padrão) e anexa arquivos quando o modelo tiver esse atributo.

Não há webhooks: o cliente consome a API. O portal não é o produto: é landing, cadastro, dashboard da conta/ambiente e, depois, planos/pagamentos. Staff opera em `admin.app.com` (só pela URL). Usuários do portal **não** são os usuários do tenant.

Público inicial: demonstração do TCC e equipes que prototipam um backend CRUD isolado por cliente.

Resultado esperado: aplicação no ar + código + testes que mostrem os três hosts, o cadastro que depois provisiona tenant + owner, modelagem dinâmica, API gerada, UI de registros, RBAC e um SQLite por organização num monolito Rails.

## Stack

**Rails 8.1** e Ruby em `.ruby-version` (hoje 4.0). Nome interno: `projeto-api`. Padrões do framework. SQLite, Hotwire, importmap, Tailwind (`tailwindcss-rails`), daisyUI 5 standalone (sem Node no v1), Active Storage em disco, I18n (`en` default e `pt-BR`), Solid Cache/Queue/Cable (Queue in-Puma), Kamal, Thruster, Minitest, RuboCop omakase, Brakeman, bundler-audit, Action Mailer.

Não usar Devise no v1. Gerador `bin/rails generate authentication`: o código da sessão fica na app.

**Não entra no v1:** Postgres, MySQL, Redis, Sidekiq, RSpec, FactoryBot, Webpack, esbuild, jbuilder, Action Mailbox, Action Text, Packwerk, engines, Kubernetes, segundo host web, LB Oracle, Let's Encrypt wildcard, GHCR, GraphQL, HATEOAS, webhooks de saída.

Se daisyUI exigir Node, ADR/decisão neste arquivo primeiro. Sem `package.json` no plano atual.

UI em HTML no monolito, não SPA. A UI não consome a API gerada.

## Glossário

| Termo | Significado |
| --- | --- |
| Plataforma | O SaaS como um todo (um processo Rails, três hosts). |
| Portal | Superfície em `app.com`: landing, páginas estáticas, cadastro/login e **dashboard** autenticado. |
| Dashboard | Área autenticada do portal **no apex** (`/dashboard`). Home, conta, plano, o ambiente. Não é host. Não é tenant. |
| Admin da plataforma | Superfície em `admin.app.com` (slug **reservado**). Staff: orgs, metadados, planos (gancho). Sem link a partir do portal. |
| Platform::User | Identidade do portal (e do staff). Módulo `Platform`. Vive no plano de controle. **Não** é o usuário de `{slug}.app.com`. |
| Platform::Organization | Registry no plano de controle: a existência do tenant (nome, slug, plan, status). **Não** existe no SQLite do cliente. |
| Organizations::User | Identidade do produto (CP4). Módulo `Organizations`. Vive no SQLite daquele tenant. Sessão, grupos e papéis só existem ali. |
| Organização / tenant | Cliente comercial. Slug no host. **Um arquivo SQLite.** Tem N projetos. v1: **um** por `Platform::User`. |
| Slug | Identifier do host: único na plataforma, só `[a-z0-9]`, 3–32 caracteres. Não pode ser reservado. |
| Plano de controle | SQLite **untenanted**, schema **diferente** do tenant. Não é “tenant A”. `Platform::User`, registry/metadados das orgs, grupos de staff, lugar futuro de planos. Não guarda projetos, catálogo, registros nem `Organizations::User`. |
| Catálogo de modelos | Metadados no SQLite do tenant, por projeto. |
| Projeto | Espaço de modelagem dentro do tenant. PK numérica; `identifier` aleatório gerado (URL). Não tem banco próprio. |
| Identifier | String pública na URL (projeto gerado, modelo). Não é o id numérico. |
| Modelo | Entidade definida pelo usuário. Depois de publicado, vira tabela (namespaced pelo projeto). Na permissão, o **recurso** é o identifier desse modelo. |
| Atributo | Campo do modelo: nome, tipo, obrigatório, único. Arquivo é tipo de plataforma (storage), não coluna BLOB. Relação é atributo no lado que fica com a FK. |
| Relação | Vínculo entre modelos do mesmo projeto. Configurada no modelo que **guarda a FK**. v1: N:1 e 1:1 (FK única). 1:N só como inverso na leitura. N:N: gancho (modelo auxiliar). |
| Modelo auxiliar | Gancho N:N: modelo gerado para a tabela de junção, listado à parte, flag de relação. Não entra no v1. |
| Registro | Linha da tabela de um modelo publicado. |
| Modelo com dono | Flag no modelo: cada registro ganha `Organizations::User` dono na criação. Sem permissão de escopo `all`, a pessoa só vê/lista/relaciona os **seus**. |
| Publicar | Materializa/atualiza a tabela e passa a expor UI e API. Só mudanças não destrutivas no v1. |
| Recurso | Alvo de permissão: identifier de modelo, `*`, `schema`, `projects`, `users`, `groups`, `roles`, `api`. |
| Grupo `owners` / papel `owner` | Seed do tenant: acesso total naquele ambiente (`manage` em `*` em todos os projetos, escopo `all`). O comprador entra nesse grupo. |
| Grupo `members` | Seed do tenant: papel mínimo para entrar e usar o tenant depois de convite/criação. |
| Clone de credencial | Na criação do tenant, copia e-mail, nome, sobrenome e `password_digest` do `Platform::User` para um `Organizations::User` novo. Depois as senhas **divergem**. |
| Authorization | Namespace: `Checker`, `Graph`, `Authorizable`. Sem classe, sem catálogo de recursos, sem tabela. Overlay: `applies?`. Persistências em `Platform` e `Organizations`. |
| API gerada | `{slug}.app.com/api/projects/:project_identifier/:model_identifier`. `Organizations::User` via JWT e/ou Basic (esquemas **do tenant**). |

No produto, “tenant” e “organização” são o mesmo cliente. No código da gem, `current_tenant` é a organização. `Platform::User` e `Organizations::User` **nunca** compartilham tabela nem sessão.

Apex e `admin` **não** são tenants da gem. Só `{slug}` ativa o middleware tenanted. Cada arquivo SQLite de cliente comporta-se como um mundo único.

## Fora do v1

Não entra no caminho crítico. Itens **gancho** devem permanecer fáceis de acrescentar.

- Cobrança, planos pagos, trial, gateway **externo**, páginas de pricing (**gancho:** `plan` e status na org; domínio `Billing`; dashboard vira compra)
- Host `dashboard.app.com` (**gancho:** slug reservado `dashboard`; cookie host-only impede reutilizar a sessão do apex)
- Vários ambientes por Platform::User (v1 é 1:1)
- Sincronizar senha/e-mail entre portal e tenant depois do clone na criação
- Identidade única portal ↔ tenant (SSO entre `app.com` e `{slug}.app.com`)
- SSO, OAuth, SAML, 2FA (**gancho:** emissão de Session **por superfície**)
- Convite de Platform::User como “membro da org” para usar o produto
- Staff impersonar / abrir o SQLite do tenant (**fora** no v1; admin não é backoffice do cliente)
- Telefone, notificações por conta
- Página de documentação no apex
- Feature flags e auditoria no admin
- API keys opacas (**gancho:** substituem ou somam ao Basic; tela no tenant; esquema `api_key` no tenant)
- Webhooks HTTP de saída (**fora**, sem gancho)
- OpenAPI (**desejável**, não prioridade)
- HATEOAS, GraphQL, gRPC, SQL arbitrário na API
- Banco compartilhado com `tenant_id` entre clientes; Postgres/MySQL como datastore do tenant
- Redis/Sidekiq; Packwerk, engines, microsserviços
- Construtor de telas além do CRUD
- Relacionamento N:N (**gancho:** modelo auxiliar; contrato na secção Modelagem)
- Mudança destrutiva de schema
- Multi-região / vários hosts web compartilhando SQLite
- White-label / domínio customizado além do subdomínio
- App mobile nativo; colaboração simultânea (presência / CRDT)

## Hosts e identidades

Um monolito, **três hosts**, **dois bancos de identidade**. O “dashboard” é caminho no apex, não um quarto DNS.

```
 app.com                    admin.app.com           acme.app.com
 (portal: público           (staff; slug reservado) (tenant)
  + dashboard /dashboard)
      │                            │                      │
      └──────── plano de ──────────┘                      │
                controle                                  │
                untenanted                                ▼
                Platform::User                       SQLite do tenant
                orgs / metadados / plano           Organizations::User, projetos,
                grupos users/admins                catálogo, registros
```

| Host | Superfície | Banco |
| --- | --- | --- |
| `app.com` (apex; `www` redireciona) | Público: landing, pricing/docs **depois**, cadastro/login. Autenticado: dashboard (conta, plano livre, o ambiente) | Plano de controle |
| `admin.app.com` | Staff: orgs, metadados, ganchos de plano/pagamento | Plano de controle |
| `{slug}.app.com` | Produto: projetos, modelos, registros, RBAC, API gerada | SQLite daquele tenant |

O DNS em produção é apex + wildcard (`*.dominio`). `admin` cai no wildcard; a **aplicação** trata esse host como staff, não como tenant.

**Slugs reservados** (nunca viram tenant, nunca ganham SQLite): `www`, `admin`, `app`, `api`, `mail`, `status`, `support`, `help`, `docs`, `static`, `assets`, `cdn`, `pages`, `raspberry`, `dashboard`.

Slug: único, `[a-z0-9]`, 3–32 caracteres. Nome de exibição pode coincidir ou ser editado depois nos metadados.

### Quem é quem

| Pessoa | Onde existe | Para que serve |
| --- | --- | --- |
| Visitante | — | Vê a landing em `app.com` |
| Dono no portal | `Platform::User` no grupo `users` | Cadastro, dashboard, **um** ambiente, billing futuro |
| Staff | `Platform::User` no grupo `admins` | `admin.app.com` (URL direta) |
| Owner do produto | `Organizations::User` no grupo `owners` | Usa `{slug}.app.com` com acesso total |
| Colega | só `Organizations::User` (convite ou criação) | Nunca aparece em `app.com` |

O mesmo e-mail pode existir como `Platform::User` **e** como `Organizations::User` naquela org. São linhas independentes. Unicidade de e-mail é **por banco**, não global.

Cookie de sessão **host-only** (sem `Domain=.app.com`). Sessão do portal é inválida no tenant e entre slugs. CSRF e reset de senha usam o host da superfície. Por isso login/cadastro do Platform::User ficam no apex, junto do dashboard — um host `dashboard.app.com` no v1 quebraria a sessão.

v1: um Platform::User tem **no máximo uma** organização (`created_by_platform_user_id` único). Cadastro **não** cria o tenant. Quem já tem org não cria outra.

### Jornada do portal

Diagramas: [diagrams/jornada-portal.md](./diagrams/jornada-portal.md), [diagrams/provisionamento.md](./diagrams/provisionamento.md).

1. Landing apresenta o produto. CTA único para o dashboard: se houver sessão no apex, `/dashboard`; senão `/login` (atalho para cadastro).
2. Cadastro público: **nome, sobrenome, e-mail, senha**. Cria Platform::User no grupo `users`. Não pede slug. E-mail já existente: recusa.
3. Dashboard: conta (nome, sobrenome, e-mail, senha, locale `en` / `pt-BR`, aparência `system` / `light` / `dark`). Telefone e notificações: fora. Aparência omissa = sistema (`prefers-color-scheme`); uma escolha explícita prevalece ([style.md](./style.md)).
4. Plano: v1 só o **livre** (limites abaixo). Pago = página de pricing **depois** + gateway externo. Não implementar checkout.
5. Criar ambiente: nome de exibição + slug. Verificações: formato, unicidade, não reservado, 1:1. Dispara provisionamento.
6. Quando `success`: a tela da organização mostra o link e abre `{slug}.app.com` numa nova aba. Cookie do apex **não** autentica o slug.

Limites do plano livre (invariante v1; `Billing` só troca os números depois):

| Recurso | Teto |
| --- | --- |
| Projetos | 5 |
| Modelos publicados (soma dos projetos) | 30 |
| Organizations::User | 15 |
| Arquivo | 5 MB; `image/png`, `image/jpeg`, `image/webp`, `application/pdf` |

Gancho de ciclo de vida comercial (não implementar): livre → pago; pago → livre só dentro dos tetos; assinatura cancelada fora dos tetos → org `blocked`; depois de um prazo → `discarded` (marcada como excluída, sem apagar o SQLite de imediato).

### Provisionamento (criar ambiente)

Uma unidade de trabalho **depois** do cadastro. Se falhar no meio, não deixar org “meia” sem SQLite ou sem owner. Status no plano de controle permite retry.

1. Recusa se o Platform::User já tem org em voo ou pronta (exceto retry após erro/cancelado).
2. Cria ou reabre `Platform::Organization` (`status=requested`) e **enfileira** o job. Nunca provisiona no request. Enquanto `requested`, o user pode pedir cancelamento (`canceling`) — isso **não** remove o job.
3. Job inicia: se `canceling`, vira `canceled` e para. Senão `processing` (não cancela mais). `create_tenant`: arquivo SQLite + schema interno do tenant. Se o seed falhar, o job apaga o arquivo e grava `error`.
4. Semeia grupo `owners` + papel `owner` (`manage` em `*`, todos os projetos, escopo `all`) e grupo `members` + papel mínimo (entrar no tenant).
5. Cria Organizations::User com e-mail, nome, sobrenome e **cópia do `password_digest` naquele instante**; coloca-o em `owners`.
6. Cria o projeto padrão (identifier aleatório, nome = nome de exibição da org).
7. `status=success`. Só então `{slug}.app.com` é acessível. **Não** reutilizar o cookie do portal.

Não há FK Organizations::User → Platform::User. Não sincronizar depois. O vínculo “este Platform::User criou esta org” é metadado, não login no tenant.

Falha ou cancelamento: `error` / `canceled`, nova tentativa só após 1 hora. Slug não abre em `requested`, `canceling`, `processing`, `error` nem `canceled`.

### O que cada superfície não faz

- Portal: não abre projetos, não faz CRUD de registros, não emite token da API gerada. Não aponta para `admin`.
- Admin: não é o backoffice do cliente; não lê o SQLite do tenant para CRUD de negócio nem “entra no tenant como admin”. Staff não se cadastra no fluxo público.
- Apex e `admin` nunca ativam o middleware tenanted. `Platform` não autentica `{slug}.app.com`.

### Implicações (não reabrir)

- **Dois `User`.** Gerador Rails 8 duas vezes, ou um concern e duas tabelas. Controllers de sessão distintos por constraint de host.
- **Dois schemas SQLite.** Migrações untenanted ≠ migrações tenanted. Plano de controle não é tenant da gem.
- **Três hosts, não quatro.** Dashboard = `/dashboard` no apex. Cookie host-only.
- **v1: uma conta de portal, um tenant.** Trocar senha no portal não abre o tenant com a senha nova.
- **Um Authorization, duas persistências.** Sem tabela polimórfica entre bancos. Staff = seed `users`/`admins`. RBAC de produto mora no tenant.
- **Billing fica fora do tenant.** Plano e (futuro) pagamento no plano de controle, chaveados pela organização. Gateway é serviço externo.
- **Backup é assimétrico.** Restore do tenant devolve Organizations::User. Restore do plano de controle devolve Platform::User e o registry, não os arquivos dos clientes.
- **Wildcard DNS não basta.** A app precisa da lista de reservas antes de `create_tenant`.

### Dev

Apex de desenvolvimento: **`conectar.localhost`**. HTTP, porta 3000. Sem TLS, sem DNS.

| Superfície | Produção (pretendida) | Dev |
| --- | --- | --- |
| Portal (público + dashboard) | `$APP_HOST` | `http://conectar.localhost:3000` |
| Admin | `admin.$APP_HOST` | `http://admin.conectar.localhost:3000` |
| Tenant | `{slug}.$APP_HOST` | `http://{slug}.conectar.localhost:3000` |

`config.hosts` em development inclui `conectar.localhost` e `.conectar.localhost` (o padrão Rails `.localhost` só cobre **um** rótulo). Em production: `$APP_HOST` + Regexp de **um** label no formato de slug (`[a-z0-9]{3,32}`) **inline** em `production.rb` (mesmo critério de `Tenancy::Host::LABEL` — sem carregar `app/` no boot/`assets:precompile`). Não lista de orgs e não `.$APP_HOST` solto. Existência do tenant continua no `HostConstraint`. Chrome, Edge e Firefox resolvem `*.localhost` → `127.0.0.1`. `curl` e o resolver do sistema em geral não — linhas no arquivo de hosts da máquina. Health: `http://localhost:3000/up`.

## Módulos

Monolito modular no Zeitwerk: pasta do módulo + `table_name_prefix`. Sem classe com o nome do módulo (`Platform` é só módulo). Sem Packwerk, sem engines no v1. Tela não é módulo (`Dashboard`, `Admin`, `Modeling` não existem). Um módulo não lê tabela do outro; passa por caso de uso.

Núcleo (existe antes dos addons):

```
Web              hosts, layouts, Current (um user por superfície). Sem regra de negócio.
Identidade       não é um módulo de persistência. Portal e staff: `Platform::User` / `Platform::Session`.
                 Org (CP4): `Organizations::User` / `Organizations::Session`.
                 Cookie: concern `Authentication` + overlay `Platform::Authentication`
                 (apex e admin; depois `Organizations::Authentication`). Model: `Authenticatable`.
Authorization    namespace (Checker, Graph, Authorizable). Sem classe Authorization,
                 sem catálogo, sem tabela. Overlay no Checker: `applies?`.
Tenancy          gem, slugs reservados, current_tenant só no slug.
```

Addons do plano de controle (untenanted):

```
Platform         módulo Rails (`table_name_prefix`). Sem classe Platform e sem catálogo
                 no módulo. Conta do apex, Session, grupos/papéis, Organization
                 (registry: slug, plan=free, status requested/canceling/processing/success/error/canceled), seed.
                 Job assíncrono de provisionamento. Usa Authorization.
Billing          vazio no v1; gateway externo depois, preso à org.
```

Addons do tenant (só depois do SQLite existir):

```
Organizations    User, Session, grupos e papéis do produto. Sem model do próprio ambiente.
                 Usa Authorization.
Access           flags JWT/Basic, catálogo do produto, API keys (gancho). Transversal
                 aos projetos. Convite/criação de Organizations::User.
Projects         identifier aleatório na URL; PK numérica. Seed cria o primeiro. Sem esquema de API.
Schema           catálogo, atributos, flag de dono, publicação aditiva. N:N gancho.
                 Modelo publicado vira recurso no catálogo do Access.
Records          CRUD genérico + Active Storage + recorte own/all. Sem classe por modelo.
GeneratedApi     REST genérico; JWT e/ou Basic; permissão api; sem cookie.
```

```
Web + Identidade + Authorization + Tenancy
        ├── Platform ──job de provision──► Organizations (SQLite do slug)
        │                                  └── Access (depois)
        │                                        ├── Projects
        │                                        ├── Schema
        │                                        ├── Records      → Schema, Access
        │                                        └── GeneratedApi → Schema, Access
        └── Billing (depois) → Platform::Organization
```

- `GeneratedApi` e `Records` não conhecem `Platform`. `Schema` não chama `GeneratedApi`.
- `Platform` não consulta tabela de negócio do tenant. `Access` não lê `Platform::User`. Sem classe com nome de módulo e sem módulo solto com nome de classe (`Platform::Authentication`, não `Authentication`).
- `Projects` não guarda JWT/Basic. `Billing` não entra em Records.

| Onde persiste | Quem |
| --- | --- |
| Plano de controle | Platform (User, Organization), Billing futuro |
| SQLite do tenant | Organizations (User, grupos, papéis), Access, Projects, Schema, Records |
| Código só (sem tabela) | Authorization, Web, Tenancy (gem + constraints) |
| Disco / Solid | blobs Active Storage; Queue/Cache/Cable |

### Authorization

Um mecanismo, duas persistências. Sem classe `Authorization`: o namespace tem `Checker`, `Graph` e `Authorizable` (código, sem tabela). `Platform::Group` e `Organizations::Group` incluem o grafo; `Platform::User` e `Organizations::User` incluem `Authorizable`. A conexão AR não se mistura.

O `Checker` não tem catálogo. Compara a string `resource` da permissão com a da ação (`allow?(:organizations, :read)`). Sem linha → negado. Não existe JSON `projeto_a.modelo_b.index`. Overlay da org: subclasse (ou o User aponta outro checker via `authorization_checker_class`) e sobrescreve `applies?` para `project`, `scope` e recurso `*`. `allow?` já aceita `**context`.

Recursos **não** são do núcleo. Cada persistência valida o que pode gravar na permissão:

| | Portal (`Platform::Permission`) | Org (`Organizations::Permission`, CP4) |
| --- | --- | --- |
| O que é um recurso | conjunto **fechado** (`organizations`, `platform_users`, `billing`, `groups`, `roles`) | `*`, `schema`, `projects`, `users`, `groups`, `roles`, `api` **e** identifier de modelo publicado |
| Onde mora | constante no model que valida (`RESOURCES`) | dado do Schema, não constante |

Constante no portal porque o plano de controle não ganha recurso novo quando alguém publica um modelo. Na org isso acontece o tempo todo: a lista muda por projeto. Authorization reutilizado **não** pode ter essa lista.

```
User ── memberships ── Group ── group_roles ── Role ── permissions (só allow)
```

Membership é só o pertencimento **usuário ↔ grupo**. Grupos e papéis são N:N (`GroupRole`). União dos papéis de todos os grupos do usuário. Sem allow → negado.

Cadastro no portal: `Platform::User` entra no grupo padrão ao criar (`after_create`). O grupo padrão é `users` (seed). **TODO:** persistir qual grupo é o padrão (setting no admin).

Grupo **restrito** (`restricted`): só quem já é admin (membro de algum grupo restrito) pode entrar, ou o seed via `Membership.grant_restricted!`. Admin pode estar em qualquer grupo. Usuário comum não entra em grupo só de staff. Seed: `admins` é restrito; `users` não pode ser marcado restrito.

Seeds: `users`/`admins` (portal) e `owners`/`members` (tenant, CP4).

| | `Platform` | `Organizations` |
| --- | --- | --- |
| User | `Platform::User` | `Organizations::User` |
| Recurso | `organizations`, `platform_users`, `billing`, `groups`, `roles` | `*`, `schema`, `projects`, `users`, `groups`, `roles`, `api`, identifier de modelo |
| Recorte | — | `project` (`*` ou identifier), `scope` (`own` \| `all`) |
| v1 | Seed + UI de grupos/papéis em `admin.*`. Host staff = grupo restrito (`admin?`). Portal: ownership do ambiente; recurso `organizations` só no admin | Seed + UI no checkpoint de RBAC |

Ações: `read | create | update | delete` (`manage` = as quatro). `read` = listar e ver. `all` = ver tudo em modelo com dono. `api` = JWT/Basic. `projects` / `users` / `groups` / `roles` / `schema` = o addon correspondente.

Diagrama: [diagrams/acesso.md](./diagrams/acesso.md).

## Comportamento

Atores: visitante, Platform::User (portal), staff (`admin.app.com`), Organizations::User (produto; em especial o grupo `owners`). Locale das telas: `pt-BR` e `en`. Identifiers e rotas em inglês.

### Portal (`app.com`)

- Landing / home. Pricing e docs **depois**; v1 só a home + cadastro/login + dashboard.
- Cadastro público (v1 grátis): nome, sobrenome, e-mail, senha. Novo usuário entra no grupo padrão `users` (papel `member` sem permissões de catálogo staff).
- Login/logout e reset de senha **só deste host**.
- Dashboard autenticado (`PortalController`): conta, plano livre (informativo), criar ou acompanhar **o** ambiente por **ownership** (`created_by`) — não pelo recurso `organizations` do catálogo. Sem UI de grupos/papéis na account — isso fica no admin.
- Staff **não** se cadastra aqui. Platform::User comum **não** entra em `admin.app.com`. Sem botão para o admin.

### Tenant (`{slug}.app.com`)

- Login/logout e reset de senha **deste host**, contra Organizations::User.
- Quem já tem tenant entra **direto** nesta URL.
- Usuários em `/users` (permissão `users`): listar/criar/editar/excluir via Formable; na criação quem tem `users` informa a senha. Convite (e-mail; o colega define a senha) fica para depois. O colega **não** ganha Platform::User. Se quiser um ambiente próprio, cadastra-se no portal à parte.
- Home do tenant (`/`): home de fato (conteúdo depois). Não lista projetos.
- Projetos: página própria (`/projects`), item da sidebar **abaixo de Home**.
- Grupos e papéis são do **tenant** (transversais). Uma role declara permissões **por projeto**.
- API gerada neste host, autenticando Organizations::User, se o tenant tiver o esquema ligado e a role tiver `api`.

### Admin (`admin.app.com`)

- Slug reservado: o resolvedor **não** trata como tenant. Só URL direta.
- Só membro de grupo **restrito** (`admin?`; seed `admins`). Login neste host; a sessão do apex não entra. Quem não é admin recebe a mesma recusa de credencial inválida. Telas autenticadas exigem `admin?` de novo a cada pedido. Acesso ao host **não** é uma permissão de catálogo.
- v1: home, organizações (lista do registry — recurso `organizations`), usuários do portal (`/users`, `platform_users`), grupos e papéis (`/groups`, `/roles`), conta do próprio staff. Detalhe de org, planos, flags, logs: gancho.
- Não gerencia modelos/registros do cliente. Sem módulo `Admin`: é o mesmo `Platform::User` e o overlay de autenticação do plano de controle. Papéis com recursos de staff só em grupos restritos; o grupo aberto `users` não carrega permissões de catálogo (ambiente do portal = ownership).

### Projeto

- Organizations::User com permissão `projects` cria: **nome**; o **`identifier`** é gerado (12 caracteres `[a-z0-9]`), único na organização, imutável. PK numérica como nos outros models. O projeto **pertence à organização**, não a um usuário — sem `created_by`.
- O seed do tenant **sempre** cria um projeto (identifier aleatório, nome = nome de exibição da org). Sempre existe pelo menos um; não se apaga o último.
- Não cria banco novo. Grava no SQLite do tenant.
- Criador que ainda não é tenant owner recebe `manage` em `*` **daquele** projeto (escopo `all`). Quem já está em `owners` já tem acesso total.
- Listar e criar em `/projects`. Ver o registro em `/projects/{id}` (PK). O **identifier** é a raiz do produto (`/{identifier}/…`), não a ficha do projeto. Arquivar/excluir (quem tiver permissão), nunca o último.
- O ambiente trata **um** projeto por vez. Páginas transversais não levam identifier: `/`, `/projects`, `/users`, `/groups`, `/roles`, `/account`, login e senha. O resto (modelagem, registros, e o que a sidebar do produto apontar) vive em `/{project_identifier}/…`.
- Quem pode ver/selecionar um projeto é o **Checker** (`permitted_project_identifiers`). O seletor e `Project.visible_to` só listam esses. Pedido a `/{identifier}/…` sem permissão naquele projeto → 403; modelo inexistente para quem tem acesso → 404.
- Contexto atual (rótulo do seletor em página transversal): cookie host-only `project_identifier` (mesmo critério do `session_token`). Pedido a `/{identifier}/…` atualiza o cookie. Ausente ou inválido → o primeiro projeto permitido (id).
- Seletor na sidebar (casca compartilhada, no v1 só o tenant preenche): entre lockup e busca, a mesma caixa da busca. daisyUI `select` nativo (como idioma/aparência). Rótulo = nome do projeto atual. A lista mostra os visíveis; escolher um navega para `/{identifier}` (contexto do produto) e grava o cookie. Portal e admin omitem o slot. Trilho colapsado: o mesmo select, estreito.

### Modelagem

Quem tem `schema` no projeto (tenant owners têm):

- Cria modelo (nome de exibição + identifier). Teto do plano livre.
- Atributos: nome; tipo; obrigatório; único. Tipos: texto, inteiro, decimal, booleano, data, data/hora, enumeração, arquivo, relação.
- Relação: aponta para **outro modelo** (não para um registro) e para o tipo. Só se configura no modelo que fica com a FK. v1: **N:1** e **1:1** (N:1 + unique na FK). Não há “1:N dono da chave” — o inverso aparece na leitura/UI. N:N: gancho.
- Flag **modelo com dono**: na criação do registro, preenche o Organizations::User dono. Modelos auxiliares N:N (gancho) herdam a flag do modelo principal.
- Salva rascunho e **publica**. Só então existem tabela, UI e API.

N:N (contrato do gancho, não implementar): gera modelo auxiliar (flag de relação), listado à parte; não grava FK em X e Y — os dois apontam para o auxiliar. O auxiliar aceita atributos extra como um modelo normal.

Regras v1: identifier do modelo imutável após a primeira publicação; identifier único por projeto; publicar só aceita mudanças **não destrutivas** (modelo novo, atributo opcional novo, relação N:1 ou 1:1 nova). Proibido: remover atributo ou modelo, renomear identifier, mudar tipo, tornar obrigatório um campo que já tem nulos, unique em coluna com duplicatas.

Diagrama: [diagrams/modelagem.md](./diagrams/modelagem.md).

### CRUD web

`/{project_identifier}/{model_identifier}` em `{slug}.app.com`

- Lista paginada, new/edit/show, delete com confirmação. Recorte `own`/`all` quando o modelo tem dono.
- Arquivo: upload na UI → Active Storage (direct upload só com sessão no host tenant, rate limit 30/3 min por usuário; autorização de recurso no attach); a página mostra o anexo. Blobs unattached há mais de 2 dias são purgados no recurring de produção.
- Relação N:1 / 1:1: seletor dos registros visíveis da classe alvo (permissão + escopo). N:N (gancho): seleção múltipla; atributos do auxiliar, se houver, na mesma UI.
- Papéis escondem ações na UI; o servidor ainda autoriza o POST.
- Hotwire. Decisão de widget (select vs busca) na fatia de UI, não aqui.

### Acesso (dentro do tenant)

Grupos e papéis são **transversais** aos projetos. O recorte por projeto está na **permissão**, não numa cópia de usuários por projeto.

```
Organizations::User ── memberships ── Group ── group_roles ── Role ── permissions
                                          (projeto × recurso × ação × escopo)
```

- Grupo `owners` / papel `owner`: `manage` em `*` em **todo** o tenant, escopo `all`, inclui `api`.
- Grupo `members`: papel mínimo — `groups` `read` com escopo `own` (ver os próprios grupos; sem papéis nem resto do produto). Tenants já provisionados recebem essa linha na migration tenant `EnsureMemberGroupsReadBaseline` (via `db:prepare`).
- Owner (ou quem tem `users` / `groups` / `roles`) cria usuários, grupos e papéis. Permissões só allow.
- Grupos e papéis têm **nome** (rótulo) e **identifier** opaco (`Tenancy::Identifier`, como em Project). Seeds usam identifiers fixos protegidos (`owners`/`members`, `owner`/`member`).
- Recursos **transversais** (`users`, `groups`, `roles`, `projects`, `api`) só com `project: "*"` — não se amarram a um projeto. `api` é o gate JWT/Basic; o que a API pode fazer nos models segue as mesmas linhas de recurso da UI (`schema` / modelo / `*`).
- Escopo `own` em `users`: usuários que já pertencem a grupos que o ator pode ler (não o tenant inteiro). Em `groups`: só grupos em que o usuário é membro. Em `roles`: só papéis ligados a esses grupos. `all`: qualquer registro. Quem edita membros/papéis de um grupo precisa cobrir (`covered_by?`) todos os papéis daquele grupo — impede auto-escalada entrando num grupo mais poderoso. Não se apaga o último owner nem a própria conta na tela de usuários. A ficha do grupo e a conta usam `Formable::RelationList` (lista com busca opcional; edição por checkbox ou só leitura com link).
- Recursos de **produto** (`schema`, identifiers publicados) vivem por projeto (ou `project: "*"` para todos). A matriz na UI separa Geral vs um card por projeto.
- UI e API usam o mesmo `Authorization::Checker` (catálogo do Access). Permissões transversais (`users` / `groups` / `roles` / `projects` / `api` em `project: "*"`) **não** contam como acesso a todo identifier de projeto no seletor/`/{identifier}`.

Portal: Platform::User autenticado só vê a org em que é `created_by`. Admin: staff vê todas. Autenticado no tenant sem permissão no projeto → 403. Modelo inexistente para quem tem acesso → 404. Sessão do portal em `{slug}.app.com` → não autenticado. Cookie HTML não autentica `/api`. Platform::User não obtém JWT nem passa em Basic.

### Transversal

- Query de negócio de um tenant nunca lê o SQLite de outro.
- Sem contexto de tenant, não há query tenantada.
- Projetos no mesmo tenant isolam-se por identifier / prefixo de tabela / RBAC.
- Toda ação em recurso de projeto é autorizada no servidor.
- Logs sem senha, token JWT nem header `Authorization`.
- Id numérico de registro não é único na plataforma. URLs levam host (slug) + identifier de projeto.
- Cache, jobs e GlobalID carregam o tenant (gem). Teste deve falhar se um job vazar para outro tenant.

## URLs

### Portal — `app.com`

| Caminho | Uso |
| --- | --- |
| `/` | landing / home |
| `/pricing` | estático, **depois**; v1 pode 404 ou omitir |
| `/signup` | cadastro Platform::User (sem slug) |
| `/login` | sessão Platform::User |
| `/password` | reset de senha do **portal** |
| `/dashboard` | home autenticada: resumo do que importa (v1 placeholder) |
| `/dashboard/organization` | o ambiente (steps + create; em `success`, nome + URL) |
| `/dashboard/plan` | plano livre, informativo |
| `/dashboard/account` | nome, sobrenome, e-mail, senha, locale, aparência |

Sem `/projects`, sem `/api`. Sem link para `admin`.

### Admin — `admin.app.com`

| Caminho | Uso |
| --- | --- |
| `/` | home do plano de controle (v1 placeholder) |
| `/login` | sessão staff (mesmo `Platform::User`) |
| `/account` | conta do staff |
| `/organizations` | todas as orgs, metadados (nome, slug, status, plano, criador) |
| `/organizations/{id}` | detalhe; ganchos de plano/pagamento |
| `/users` | Platform::User (lista/criar/editar; senha em branco na edição mantém a atual) |
| `/groups` | grupos do plano de controle (membros e papéis) |
| `/roles` | papéis e permissões do plano de controle (catálogo fechado; sem project/scope) |

### Tenant — `{slug}.app.com`

| Caminho | Uso |
| --- | --- |
| `/login` | sessão Organizations::User |
| `/password` | reset de senha do **tenant** |
| `/account` | nome, sobrenome, e-mail, senha, locale, aparência |
| `/` | home do tenant (conteúdo depois) |
| `/projects` | lista de projetos do tenant (criar, teto do plano) |
| `/users` | Organizations::User (criar com senha; teto 15 no plano livre) |
| `/groups` | grupos do tenant (RBAC) |
| `/roles` | papéis e permissões do tenant (RBAC) |
| `/{identifier}` | home do projeto atual (conteúdo depois) |
| `/{identifier}/models` | modelagem |
| `/{identifier}/{model}` | lista de registros |
| `/{identifier}/{model}/new` | criar |
| `/{identifier}/{model}/{id}` | ver |
| `/{identifier}/{model}/{id}/edit` | editar |

### API (só no host do tenant)

| Caminho | Uso |
| --- | --- |
| `/api/tokens` | emitir JWT (e-mail/senha do Organizations::User) |
| `/api/projects/{identifier}/{model}` | coleção |
| `/api/projects/{identifier}/{model}/{id}` | item |

A API **mantém** o segmento `projects`. Só a UI web usa `/{identifier}/…` sem esse prefixo.

## Isolamento

1. **Processo compartilhado** — uma app Rails, três hosts.
2. **Organização (tenant)** — arquivo SQLite distinto + prefixo de blobs no storage.
3. **Projeto** — partição lógica no mesmo arquivo (`identifier`, prefixo de tabela, RBAC).
4. **Identidade** — Platform::User e Organizations::User em schemas e bancos diferentes.

Query de negócio do tenant exige `current_tenant` (a gem deve falhar se faltar).

```
storage/
  untenanted.sqlite3          # plano de controle
  tenants/<org-tenant-id>/main.sqlite3
  tenants/<org-tenant-id>/    # blobs Active Storage, isolados
  cache, queue, cable (Solid)
```

Path exato: `database.yml` + GUIDE da gem + config do Active Storage. Volume de produção: [infra.md](./infra.md).

A gem `activerecord-tenanted` resolve o arquivo pelo slug do host. Apex e `admin` usam só o SQLite untenanted. Cada tenant é transparente para o outro: no processo, com `current_tenant` certo, as queries não vêem o vizinho.

## API gerada

Host: `{slug}` (nunca apex, nunca `admin`). Base: `/api/projects/{project_identifier}/{model_identifier}`. Identifiers são strings. Um controlador genérico resolve o catálogo, autoriza, valida e persiste. Sem arquivos Ruby por modelo do usuário. JSON. Sem XML, sem cookie, sem HATEOAS, sem webhooks. Modelo só aparece aqui **depois de publicado**.

| Método | Caminho | Ação |
| --- | --- | --- |
| GET | `/` | listar |
| POST | `/` | criar |
| GET | `/{id}` | ler |
| PATCH | `/{id}` | atualizar |
| DELETE | `/{id}` | excluir |

`{id}` do registro pode ser o id interno do item; o que não é numérico de banco na URL é o **projeto** (e o modelo).

### Autenticação (por tenant)

Credenciais = Organizations::User (e-mail/senha) e, no Basic, o mesmo par. Platform::User e cookie HTML não valem. Quem chama precisa da permissão `api`. Padrão ao criar o tenant: **os dois esquemas ligados**. Esquema desligado → 401 mesmo com senha correta. Flags no tenant (`Access`), não no projeto.

| Esquema | Header / fluxo |
| --- | --- |
| JWT | `POST /api/tokens` com e-mail e senha → `Authorization: Bearer <jwt>` |
| HTTP Basic | `Authorization: Basic` + `base64(email:password)` em cada request |

API keys (token opaco no banco, tela de gestão): **gancho**. Quando existirem, entram como terceiro esquema no mesmo interruptor do tenant.

`Accept: application/json`. `Content-Type: application/json` em escrita.

JWT: claims `sub` (id do Organizations::User), `tenant` (slug), `exp`. Não amarrar o token a um único projeto: o path escolhe o projeto; o RBAC decide. Assinatura com `secret_key_base`. Sem refresh token e sem denylist no v1; TTL **1 hora**. Trocar a senha invalida Basic na hora; JWT vale até expirar. Se JWT estiver desligado no tenant, `POST /api/tokens` responde 401.

Basic: só faz sentido em HTTPS (produção com `force_ssl`). Cada request revalida o digest. Rate limit no endpoint de tokens **e** em Basic. 401 em JSON, não o diálogo nativo do browser como contrato. `WWW-Authenticate` pode anunciar os esquemas ligados naquele tenant.

Sem OAuth na API no v1.

### Corpo

- Escrita: chaves = identifiers dos atributos. N:1 e 1:1: id do registro relacionado (visível ao autor da request).
- Arquivo na escrita, por atributo: `{ "filename", "content_type", "data": "<base64>" }`.
- Leitura de arquivo: `filename`, `content_type`, `byte_size`, `url` (não o base64 por padrão; não o blob no SQLite).
- Lista: `{ "data": [ ... ], "meta": { "page", "per_page", "total" } }`. Default `per_page`: 25.

| Código | Quando |
| --- | --- |
| 200 | leitura/lista/patch |
| 201 | criação |
| 204 | delete |
| 401 | sem credencial, inválida, JWT expirado, ou esquema desligado no tenant |
| 403 | autenticado sem permissão (inclui falta de `api`) |
| 404 | modelo ou registro inexistente neste projeto (ou fora do escopo `own`) |
| 409 | conflito |
| 422 | validação de schema |
| 429 | rate limit (quando existir) |

OpenAPI só se for gerado barato do catálogo. Não é prioridade.

**Não haverá webhooks.** Sem tabela de endpoints, sem worker de entrega HTTP, sem assinatura de payload para terceiros. Jobs internos (provisionar SQLite, publicar schema, Active Storage) não são webhook. Quem precisa de push faz polling.

## Schema, arquivos e evolução

Projeto e modelo na URL usam `identifier` (string), único no escopo certo. O id numérico do banco não aparece na URL pública.

Tipos v1 persistidos em coluna SQLite: texto, inteiro, decimal, booleano, data, data/hora, enumeração.

**Arquivo** não é `BLOB` SQLite. Active Storage guarda os bytes (disco em `storage/`, isolado por tenant); a tabela guarda a associação. Regras (obrigatório, MIME) no catálogo. Não usar serviço global único sem prefixo de tenant. `POST /rails/active_storage/direct_uploads` exige host tenant + sessão `Organizations`; `allow?` no attach. Purge diário de unattached (`config/recurring.yml`).

- **UI:** `file_field`, o controller faz `attach`.
- **API:** JSON com `filename`, `content_type` e `data` em base64. O servidor decodifica, valida tamanho/tipo e anexa.
- **Saída UI:** link ou preview. **Saída API:** metadados + URL (expirada ou autenticada).

Teto: 5 MB; PNG, JPEG, WebP, PDF. Gateway de objeto (S3) pode substituir o disco depois sem mudar o tipo de atributo.

Relações v1: N:1 e 1:1 (FK no modelo em que a relação foi configurada; 1:1 = unique). 1:N inverso na leitura/UI. N:N depois (modelo auxiliar), sem exigir migração destrutiva dos N:1 existentes.

Evolução v1: só operações não destrutivas (modelo novo, atributo **opcional** novo, relação N:1 ou 1:1 nova). Publicar o resto deve ser rejeitado. Dois projetos no mesmo tenant não compartilham o mesmo nome físico de tabela.

Registro de modelo com dono: coluna/associação de plataforma para o Organizations::User dono, não um atributo editável do catálogo.

## Jobs

Solid Queue (e Solid Cache / Cable) no SQLite da app. Em produção inicial, `SOLID_QUEUE_IN_PUMA=true`. Redis/Sidekiq só se aparecer requisito que o Solid não cubra — aí é decisão nova neste arquivo.

Jobs para trabalho lento: provisionar SQLite do tenant, publicar schema, processar uploads. Não para o request de login. Job de provisionamento corre o lock e a finalização (`processing` → `success` / `canceled` / `error`); o model só responde status e updates simples. **Não** logar `password_digest`. Se a org estiver `canceling`, o job grava `canceled` e para. Falha marca `error`. Nova tentativa 1 hora depois de `error` ou `canceled`. A tela do dashboard lê o status no request; o relógio de retry recarrega a página ao zerar.

## Testes

Minitest para unit, integração (`ActionDispatch::IntegrationTest`) e system tests (Capybara + Selenium/headless Chrome). Fixtures Rails no início; factories só se as fixtures se tornarem um problema. Sem cobertura percentual obrigatória. CI executa `bin/rails test` e `bin/rails test:system`.

Casos negativos obrigatórios: permissão negada, tenant errado, JSON 422, cookie do portal no host do tenant, slug reservado (`admin`, `dashboard`), staff sem tenanted, JWT expirado / tenant errado, Basic inválido, esquema de API desligado no tenant, sem permissão `api`, Platform::User na API = 401, cookie HTML em `/api`, segundo ambiente no mesmo Platform::User, job vazando tenant, publicação destrutiva, recorte `own` furado.

System test só nos fluxos da banca (cadastrar → dashboard → criar ambiente → projeto → publicar modelo → CRUD de registro), não em cada flash. A API genérica tem testes de integração por verbo HTTP e código de status.

## Fontes

Quando houver dúvida de “como o Rails faria”, o guia oficial — não blog, não tutoriais de SPA + API-only, não Apartment, não “service objects everywhere”.

- [Rails Guides](https://guides.rubyonrails.org/) (Layouts, Routing, Security, Multiple Databases, Testing, I18n, Active Storage)
- [Rails Doctrine](https://rubyonrails.org/doctrine)
- [GUIDE.md da activerecord-tenanted](https://github.com/basecamp/activerecord-tenanted/blob/main/GUIDE.md)
- [Hotwire](https://hotwired.dev/), [daisyUI](https://daisyui.com/), [Tailwind](https://tailwindcss.com/docs)
- OWASP [ASVS](https://owasp.org/www-project-application-security-verification-standard/) e [API Security Top 10](https://owasp.org/API-Security/)
- [RFC 7617 — HTTP Basic](https://datatracker.ietf.org/doc/html/rfc7617), [RFC 7519 — JWT](https://datatracker.ietf.org/doc/html/rfc7519)

Editor: Ruby LSP (Shopify), Herb (`bin/herb analyze`; `.herb.yml`; sem formatter no CI), Tailwind CSS IntelliSense. `ruby-lsp` no grupo `:development`; `herb` em `:development, :test`; `reactionview` em `:development` (`bin/dev-herb`).
