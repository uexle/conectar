# Arquitetura — hosts, identidades e módulos

Invariantes de superfície, identidade e organização do monolito. Visão e glossário: [overview.md](./overview.md). Comportamento de produto: [../product/behavior.md](../product/behavior.md).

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
| `app.com` (apex; `www` redireciona) | Público: landing (how-it-works, planos, docs teaser), cadastro/login. Autenticado: dashboard (conta, planos, o ambiente) | Plano de controle |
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
2. Cadastro público: **nome, sobrenome, e-mail e senha** (com confirmação, obrigatória); a conta só nasce depois de o código enviado por e-mail ser confirmado ([ADR 0002](./decisions/0002-credenciais-e-metodos-de-login.md)). Cria Platform::User no grupo `users`. Não pede slug. E-mail já existente: recusa.
3. Dashboard: conta (nome, sobrenome, e-mail, senha, locale `en` / `pt-BR`, aparência `system` / `light` / `dark`). Telefone e notificações: fora. Aparência omissa = sistema (`prefers-color-scheme`); uma escolha explícita prevalece ([style.md](../reference/style.md)).
4. Plano: a org nasce no **teste** (`plan=test`; ninguém escolhe na criação). O **padrão** (`standard`) não tem tetos de contagem; neste slice não há pedido nem editor staff — só o gancho na UI. Pago / página `/pricing` / gateway = **depois**. Não implementar checkout. Os tetos de usuários, projetos e modelos publicados lêem `Platform::Organization.plan` no plano de controle pelo slug do tenant (`limited_for?`). Sem coluna de plano no SQLite do cliente e sem módulo Billing.
5. Criar ambiente: nome de exibição + slug. Verificações: formato, unicidade, não reservado, 1:1. Dispara provisionamento.
6. Quando `success`: **Abrir ambiente** no dashboard abre `{slug}.app.com` numa nova aba. O criador com e-mail verificado pode entrar na conta correspondente com a passagem de uso único ([ADR 0008](./decisions/0008-passagem-assinada-entre-hosts.md)). Cada host mantém seu cookie.

Limites comerciais (invariante v1; `Billing` só acrescenta SKUs pagos depois):

| Recurso | Plano teste | Plano padrão |
| --- | --- | --- |
| Projetos | 5 | sem teto |
| Modelos publicados (soma dos projetos; auxiliares N:N não entram) | 30 no primeiro publish | sem teto |
| Organizations::User | 15 | sem teto |

Teto técnico dos **dois** planos (não é diferenciador comercial): arquivo 5 MB; `image/png`, `image/jpeg`, `image/webp`, `application/pdf`.

Gancho de ciclo de vida comercial (não implementar neste slice): teste → padrão via pedido + staff **depois**; pago / `blocked` / `discarded` continuam gancho. Retry de provisionamento **não** reescreve `plan`.

### Provisionamento (criar ambiente)

Uma unidade de trabalho **depois** do cadastro. Se falhar no meio, não deixar org “meia” sem SQLite ou sem owner. Status no plano de controle permite retry.

1. Recusa se o Platform::User já tem org em voo ou pronta (exceto retry após erro/cancelado).
2. Cria ou reabre `Platform::Organization` (`status=requested`) e **enfileira** o job. Nunca provisiona no request. Enquanto `requested`, o user pode pedir cancelamento (`canceling`) — isso **não** remove o job.
3. Job inicia: se `canceling`, vira `canceled` e para. Senão `processing` (não cancela mais). `create_tenant`: arquivo SQLite + schema interno do tenant. Se o seed falhar, o job apaga o arquivo e grava `error`.
4. Semeia grupo `owners` + papel `owner` (`manage` em `*`, todos os projetos, escopo `all`) e grupo `members` + papel mínimo (entrar no tenant).
5. Cria Organizations::User com e-mail, nome, sobrenome e **cópia do `password_digest` (nulo ou não) e do `email_verified_at` naquele instante**; coloca-o em `owners`.
6. Cria o projeto padrão (identifier aleatório, nome = nome de exibição da org).
7. `status=success`. Só então `{slug}.app.com` é acessível. **Não** reutilizar o cookie do portal.

Não há FK Organizations::User → Platform::User. Não sincronizar depois. O vínculo “este Platform::User criou esta org” é metadado, não login no tenant.

Falha ou cancelamento: `error` / `canceled`, nova tentativa só após 1 hora. Slug não abre em `requested`, `canceling`, `processing`, `error` nem `canceled`.

### O que cada superfície não faz

- Portal: não abre projetos, não faz CRUD de registros, não emite token da API gerada. Não aponta para `admin`.
- Admin: não é o backoffice do cliente; não lê o SQLite do tenant para CRUD de negócio nem “entra no tenant como admin”. Sobre e-mails vê só os da plataforma ([ADR 0004](./decisions/0004-registro-de-emails-enviados.md)). Staff não se cadastra no fluxo público e entra só com senha.
- Apex e `admin` nunca ativam o middleware tenanted. `Platform` não autentica `{slug}.app.com`.

### Identidade: métodos por host

Tirado de `bin/rails routes` e do código. No tenant, cada método depende de um switch de Settings → Autenticação (`Organizations::Setting[:authentication]`); o Google, também das credenciais (`Authentication::ExternalProvider.configured?`). Ausência é **decisão de produto** (com o doc que decide) ou **lacuna** (nenhum doc decide).

| Método | Portal (apex) | Tenant (`{slug}`) | Admin (`admin.`) |
| --- | --- | --- | --- |
| Senha | `/login` | `/login`; `password_enabled` | `/login`, único método |
| Código para entrar | `/login/code` | `/login/code`; `email_code_enabled` | Decisão de produto: staff só com senha ([ADR 0002](./decisions/0002-credenciais-e-metodos-de-login.md)) |
| Cadastro por código | `/signup` → `/signup/code` | `/signup` → `/signup/code`; `sign_up_enabled` com senha ou código ligado e mailer (`email_sign_up?`) | Decisão de produto: staff não se cadastra (§ O que cada superfície não faz) |
| Google para entrar | `/auth/google_oauth2` → callback (`IdentitySessionsController`) | `POST /login/google` → apex → `/login/google/consume`; `google_enabled` ([ADR 0011](./decisions/0011-google-no-tenant.md)) | Decisão de produto: staff não usa Google ([ADR 0003](./decisions/0003-google-no-portal.md), ADR 0002) |
| Google para cadastrar | No mesmo callback: e-mail verificado sem conta vira conta ([ADR 0003](./decisions/0003-google-no-portal.md)) | `POST /signup/google` → apex → `/signup/google/consume`; `sign_up_enabled` e `google_enabled` (`google_sign_up?`) | Decisão de produto: staff não se cadastra |
| Google para conectar | Callback com sessão aberta (Conta → Segurança); desconectar `DELETE /dashboard/account/identities/:id` | `POST /account/google` → apex → `/account/google/consume`; `google_enabled`; desconectar `DELETE /account/identities/:id` | Decisão de produto: staff não usa Google ([ADR 0003](./decisions/0003-google-no-portal.md)) |
| Reautenticação | `/dashboard/account/reauthentication` (senha ou código; Google não, ADR 0003) | `/account/reauthentication` (idem) | Lacuna: nenhum doc decide; o admin não tem Conta nem ação que a peça |

No tenant, os retornos assinados (Google para entrar, cadastrar e conectar; a passagem do portal, [ADR 0008](./decisions/0008-passagem-assinada-entre-hosts.md)) passam por `Authentication::ProofConsumption`; cada finalidade Google (origem, campos da prova, rota de volta, cookie, limites, evento de recusa) está em `Authentication::ProviderPurpose`. A classe de usuário e a de sessão vêm do overlay da superfície.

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
                 Org: `Organizations::User` / `Organizations::Session`.
                 Cookie: concern `Authentication` + overlay por superfície (`Platform::Authentication`
                 no apex e admin; `Organizations::Authentication` no tenant).
                 `Authentication::` é também o namespace do que os fluxos de credencial partilham
                 (login, cadastro, reset, código por e-mail, e-mail verificado, reautenticação, sessões),
                 como `Authorization::` para o acesso. Sem tabela própria; onde cada arquivo mora:
                 [rails.md § Onde colocar um concern novo](../reference/rails.md).
Audit            namespace (`Audit::Recorder`, `Audit::Auditable`, `Audit::Trail`), como `Authorization::`:
                 sem classe `Audit`, sem tabela própria. Trilha de ações sensíveis: uma tabela por
                 persistência (`Platform::AuditEvent` no plano de controle; `Organizations::AuditEvent`
                 no SQLite de cada tenant), destino sempre explícito em `trail:` (a classe da trilha). [ADR 0005].
Authorization    namespace (Checker, Graph, Authorizable). Sem classe Authorization,
                 sem catálogo, sem tabela. Overlay no Checker: `applies?`.
Tenancy          gem, slugs reservados, current_tenant só no slug.
```

Addons do plano de controle (untenanted):

```
Platform         módulo Rails (`table_name_prefix`). Sem classe Platform e sem catálogo
                 no módulo. Conta do apex, Session, grupos/papéis, Organization
                 (registry: slug, plan=test|standard, status requested/canceling/processing/success/error/canceled), seed.
                 Job assíncrono de provisionamento. Usa Authorization.
Billing          vazio no v1; gateway externo depois, preso à org.
```

Addons do tenant (só depois do SQLite existir):

```
Organizations    User, Session, grupos e papéis do produto. Sem model do próprio ambiente.
                 Usa Authorization.
Access           flags JWT/Basic (SQLite do tenant; UI `/settings` no `{slug}`), catálogo
                 do produto, API keys (gancho). Transversal aos projetos.
                 Convite/criação de Organizations::User. Settings do **admin**
                 (`/settings` no `admin.*`) são do plano de controle, não desta tabela.
Projects         identifier aleatório na URL; PK numérica. Seed cria o primeiro. Sem esquema de API.
Schema           catálogo, atributos, flag de dono, publicação aditiva. N:N via modelo auxiliar.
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
- `Platform` não consulta tabela de negócio do tenant. `Access` não lê `Platform::User`. Sem classe com nome de módulo e sem módulo solto com nome de classe (um concern não repete o nome do model que o inclui). Namespace de capacidade (`Authentication`, `Authorization`) é código sem tabela, não módulo de domínio. Não há módulo de e-mail: `ApplicationMailer` mais um registro por persistência.
- `Projects` não guarda JWT/Basic. `Billing` não entra em Records.

| Onde persiste | Quem |
| --- | --- |
| Plano de controle | Platform (User, Organization), Billing futuro |
| SQLite do tenant | Organizations (User, grupos, papéis), Access, Projects, Schema, Records |
| Código só (sem tabela) | Authorization, Web, Tenancy (gem + constraints) |
| Disco / Solid | blobs Active Storage; Queue/Cache/Cable |

### Authorization

Um mecanismo, duas persistências. Sem classe `Authorization`: o namespace tem `Checker`, `Graph` e `Authorizable` (código, sem tabela). `Platform::Group` e `Organizations::Group` incluem o grafo; `Platform::User` e `Organizations::User` incluem `Authorizable`. A conexão AR não se mistura.

O `Checker` não tem catálogo. Compara a string `resource` da permissão com a da ação (`allow?(:organizations, :read)`). Sem linha → negado. Não existe JSON `projeto_a.modelo_b.index`. Overlay da org: subclasse (ou o User aponta outro checker via `authorization_checker_class`) e sobrescreve `applies?` para `project`, `scope` e recurso `*`. `allow?` já aceita `**context`. As permissões carregam uma vez por instância do usuário (o checker memoizado no `Authorizable`) e vivem só no pedido; `reload` as descarta, e nada as guarda em classe, módulo ou `Rails.cache`.

Recursos **não** são do núcleo. Cada persistência valida o que pode gravar na permissão:

| | Portal (`Platform::Permission`) | Org (`Organizations::Permission`, CP4) |
| --- | --- | --- |
| O que é um recurso | conjunto **fechado** (`organizations`, `platform_users`, `billing`, `groups`, `roles`, `emails`, `audit`) | `*`, `schema`, `projects`, `users`, `groups`, `roles`, `api`, `emails` **e** identifier de modelo publicado |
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
| Recurso | `organizations`, `platform_users`, `billing`, `groups`, `roles`, `emails` | `*`, `schema`, `projects`, `users`, `groups`, `roles`, `api`, `emails`, identifier de modelo |
| Recorte | — | `project` (`*` ou identifier), `scope` (`own` \| `all`) |
| v1 | Seed + UI de grupos/papéis em `admin.*`. Host staff = grupo restrito (`admin?`). Portal: ownership do ambiente; recurso `organizations` só no admin | Seed + UI no checkpoint de RBAC |

Ações: `read | create | update | delete` (`manage` = as quatro). `read` = listar e ver. `all` = ver tudo em modelo com dono. `api` = JWT/Basic. `projects` / `users` / `groups` / `roles` / `schema` = o addon correspondente. `emails` = a lista de e-mails enviados daquela persistência (só `read`; no tenant fica em `project: "*"`, escopo `all`).

Diagrama: [diagrams/acesso.md](./diagrams/acesso.md).

