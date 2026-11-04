# Arquitetura — visão

O que a plataforma é, o glossário e as decisões de stack que valem até o fim do v1. Índice: [../README.md](../README.md).

- Hosts, identidades e módulos: [hosts-and-modules.md](./hosts-and-modules.md)
- Diagramas (jornada, provisionamento, acesso): [diagrams/](./diagrams/)
- Comportamento e contratos de produto: [../product/behavior.md](../product/behavior.md)
- Roadmap: [../product/roadmap.md](../product/roadmap.md)
- ADRs: [decisions/](./decisions/)

Na spec, `app.com` é o placeholder dos três hosts. Dev: `conectar.localhost`. Produção: `$APP_HOST`.

## Visão

SaaS em que uma organização (tenant) modela dados no navegador, publica esses modelos como tabelas no SQLite do tenant — particionadas por projeto — e gerencia registros pela UI e por uma API REST gerada, com controle de acesso por papéis.

Dois caminhos (detalhe visual: [diagrams/jornada-portal.md](./diagrams/jornada-portal.md), [diagrams/provisionamento.md](./diagrams/provisionamento.md)):

1. **Novo cliente** — `app.com` → cadastro (Platform::User) → dashboard → cria **o** ambiente → provisiona SQLite + Organizations::User *owner* → link `{slug}.app.com`.
2. **Tenant já existente** — login direto em `{slug}.app.com`. Colegas do tenant não passam pelo portal.

No tenant: projetos, modelos, publicação, CRUD UI + API REST (JWT/Basic), RBAC aditivo, anexos. Sem webhooks de saída. Portal = landing/cadastro/dashboard (não o produto). Staff só em `admin.app.com`. Identidades portal ≠ tenant.

Público inicial: TCC e protótipos CRUD isolados por cliente. Resultado esperado: três hosts, provisionamento, modelagem dinâmica, API gerada, RBAC, SQLite por org num monolito Rails.

## Stack

**Rails 8.1** e Ruby em `.ruby-version` (hoje 4.0). Nome interno: `projeto-api`. Padrões do framework. SQLite, Hotwire, importmap, Tailwind (`tailwindcss-rails`), daisyUI 5 standalone (sem Node no v1), Active Storage em disco, I18n (`en` default e `pt-BR`), Solid Cache/Queue/Cable (Queue in-Puma), Kamal, Thruster, Minitest, RuboCop omakase, Brakeman, bundler-audit, Action Mailer. UI nova: ViewComponent (`Ui::`) com catálogo Lookbook só em development, Geist e tokens `--ui-*` ([ADR 0009](./decisions/0009-biblioteca-de-componentes.md)). Landing do portal: GSAP + ScrollTrigger vendored em `vendor/javascript` via importmap (pin/scrub); Stimulus é a fonte de verdade do estágio e do DOM da demo.

Não usar Devise no v1. Gerador `bin/rails generate authentication`: o código da sessão fica na app.

**Não entra no v1:** Postgres, MySQL, Redis, Sidekiq, RSpec, FactoryBot, Webpack, esbuild, jbuilder, Action Mailbox, Action Text, Packwerk, engines, Kubernetes, segundo host web, LB Oracle, Let's Encrypt wildcard, GHCR, GraphQL, HATEOAS, webhooks de saída.

Se daisyUI exigir Node, ADR/decisão em `docs/architecture/` primeiro. Sem `package.json` no plano atual.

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
| Modelo | Entidade definida pelo usuário; na interface chama-se **Tabela** (Table). Depois de publicado, vira tabela (namespaced pelo projeto). Na permissão, o **recurso** é o identifier desse modelo. |
| Atributo | Campo do modelo: nome, tipo, obrigatório, único. Arquivo é tipo de plataforma (storage), não coluna BLOB. Relação é atributo no lado que fica com a FK. |
| Relação | Vínculo entre modelos do mesmo projeto. Configurada no modelo que **guarda a FK** (N:1 / 1:1) ou gera um auxiliar (N:N). v1: N:1, 1:1 (FK única) e N:N. 1:N só como inverso na leitura. |
| Modelo auxiliar | N:N: modelo gerado para a tabela de junção, flag `junction`. Aceita atributos extra. |
| Registro | Linha da tabela de um modelo publicado. |
| Modelo com dono | Flag no modelo: cada registro ganha `Organizations::User` dono na criação. Sem permissão de escopo `all`, a pessoa só vê/lista/relaciona os **seus**. |
| Publicar | Materializa/atualiza a tabela e passa a expor UI e API. Só mudanças não destrutivas no v1. |
| Recurso | Alvo de permissão: identifier de modelo, `*`, `schema`, `projects`, `users`, `groups`, `roles`, `api`, `emails`. |
| Registro de e-mail | Metadados de cada envio (nunca corpo, link ou código), na persistência de quem enviou. `sent` = aceite pelo SMTP, não “chegou”. Lista somente leitura em `/emails` (admin e tenant). [ADR 0004](./decisions/0004-registro-de-emails-enviados.md). |
| Grupo `owners` / papel `owner` | Seed do tenant: acesso total naquele ambiente (`manage` em `*` em todos os projetos, escopo `all`). O comprador entra nesse grupo. |
| Grupo `members` | Seed do tenant: papel mínimo para entrar e usar o tenant depois de convite/criação. |
| Clone de credencial | Na criação do tenant, copia e-mail, nome, sobrenome, `password_digest` (nulo ou não) e `email_verified_at` do `Platform::User` para um `Organizations::User` novo. Depois as senhas **divergem**. |
| Conta sem senha | `password_digest` nulo é estado válido: a pessoa entra por código (ou Google, no portal) e pode *definir* uma senha depois. Só a API e o staff exigem senha. [ADR 0002](./decisions/0002-credenciais-e-metodos-de-login.md). |
| E-mail verificado | `email_verified_at` preenchido: a posse do e-mail foi provada. O e-mail é **imutável** e toda criação de conta o prova (exceto as criadas por owner/staff, que verificam depois). |
| Código por e-mail | Código de uso único enviado para entrar, cadastrar, verificar o e-mail ou reautenticar. Factor único, equivalente ao reset de senha: **não é MFA**. [ADR 0001](./decisions/0001-codigo-por-email.md). |
| Identidade externa | Vínculo de uma conta do portal com um provedor (hoje só Google), pelo `sub` do provedor e nunca pelo e-mail. [ADR 0003](./decisions/0003-google-no-portal.md). |
| Autenticação recente | Marca por Session de que a pessoa provou quem é há pouco (senha ou código); exigida em ação sensível sem senha a confirmar. |
| Authorization | Namespace: `Checker`, `Graph`, `Authorizable`. Sem classe, sem catálogo de recursos, sem tabela. Overlay: `applies?`. Persistências em `Platform` e `Organizations`. |
| API gerada | `{slug}.app.com/api/projects/:project_identifier/:model_identifier`. `Organizations::User` via JWT e/ou Basic (esquemas **do tenant**). |

No produto, “tenant” e “organização” são o mesmo cliente. No código da gem, `current_tenant` é a organização. `Platform::User` e `Organizations::User` **nunca** compartilham tabela nem sessão.

Apex e `admin` **não** são tenants da gem. Só `{slug}` ativa o middleware tenanted. Cada arquivo SQLite de cliente comporta-se como um mundo único.

## Fora do v1

Não entra no caminho crítico. Itens **gancho** devem permanecer fáceis de acrescentar.

- Cobrança, planos pagos, trial, gateway **externo**, páginas de pricing (**gancho:** `plan` `test`/`standard` na org; domínio `Billing`; dashboard vira compra). Dois SKUs **gratuitos** já existem; o produto ainda não troca de plano.
- Host `dashboard.app.com` (**gancho:** slug reservado `dashboard`; cookie host-only impede reutilizar a sessão do apex)
- Vários ambientes por Platform::User (v1 é 1:1)
- Sincronizar senha/e-mail entre portal e tenant depois do clone na criação
- TOTP, recovery codes, MFA (obrigatório ou na API), SAML e outros provedores além do Google (**gancho:** emissão de Session **por superfície**). O código por e-mail **não** é MFA ([ADR 0001](./decisions/0001-codigo-por-email.md)); TOTP/MFA ficou fora por decisão do dono e, se voltar, é programa próprio
- Google no `admin.*` (o portal já tem Google). O Google no `{slug}` e o login automático do dashboard no tenant **entram** na onda 6 da [revisão da plataforma](../product/roadmap.md#revisão-da-plataforma) por uma passagem assinada de uso único ([ADR 0008](./decisions/0008-passagem-assinada-entre-hosts.md)); o SSO que continua fora é o de cookie compartilhado entre hosts
- Troca ou recuperação de e-mail (o e-mail é imutável, [ADR 0002](./decisions/0002-credenciais-e-metodos-de-login.md))
- Convite de Platform::User como “membro da org” para usar o produto. O convite por e-mail de um colega no `{slug}` é o checkpoint 10 do [roadmap](../product/roadmap.md); hoje o owner cria a conta do colega (com ou sem senha) e ele entra por código ou senha
- Staff impersonar / abrir o SQLite do tenant (**fora** no v1; admin não é backoffice do cliente)
- Telefone, notificações por conta
- Página de documentação no apex
- Feature flags do plano de controle: gancho na HTML `/settings` do `admin.*` (**depois** do CP8), no mecanismo de configurações do [ADR 0007](decisions/0007-configuracoes.md). Não leem o SQLite do tenant. Staff abrir as `/settings` de um tenant: depois. Auditoria: registro próprio por persistência ([ADR 0005](decisions/0005-trilha-de-auditoria.md)); o plano de controle existe, o do tenant e os eventos de autenticação seguem no programa #145. Rollout percentual / experimento: fora.
- API keys opacas (**gancho:** substituem ou somam ao Basic; tela no tenant; esquema `api_key` no tenant)
- Webhooks HTTP de saída (**fora**, sem gancho)
- OpenAPI (**desejável**, não prioridade)
- HATEOAS, GraphQL, gRPC, SQL arbitrário na API
- Banco compartilhado com `tenant_id` entre clientes; Postgres/MySQL como datastore do tenant
- Redis/Sidekiq; Packwerk, engines, microsserviços
- Construtor de telas além do CRUD
- Mudança destrutiva de schema
- Multi-região / vários hosts web compartilhando SQLite
- White-label / domínio customizado além do subdomínio
- App mobile nativo; colaboração simultânea (presência / CRDT)

## Fontes

Quando houver dúvida de “como o Rails faria”, o guia oficial — não blog, não tutoriais de SPA + API-only, não Apartment, não “service objects everywhere”.

- [Rails Guides](https://guides.rubyonrails.org/) (Layouts, Routing, Security, Multiple Databases, Testing, I18n, Active Storage)
- [Rails Doctrine](https://rubyonrails.org/doctrine)
- [GUIDE.md da activerecord-tenanted](https://github.com/basecamp/activerecord-tenanted/blob/main/GUIDE.md)
- [Hotwire](https://hotwired.dev/), [daisyUI](https://daisyui.com/), [Tailwind](https://tailwindcss.com/docs)
- OWASP [ASVS](https://owasp.org/www-project-application-security-verification-standard/) e [API Security Top 10](https://owasp.org/API-Security/)
- [RFC 7617 — HTTP Basic](https://datatracker.ietf.org/doc/html/rfc7617), [RFC 7519 — JWT](https://datatracker.ietf.org/doc/html/rfc7519)

Editor: Ruby LSP (Shopify), Herb (`bin/herb analyze`; `.herb.yml`; sem formatter no CI), Tailwind CSS IntelliSense. `ruby-lsp` no grupo `:development`; `herb` em `:development, :test`; `reactionview` em `:development` (`bin/dev-herb`).
