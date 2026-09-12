# Engenharia

O que a plataforma é, o que constrói e as decisões que valem até o fim do v1. Deploy, git e VPS: [infra.md](./infra.md). Primeira vez local ou em produção: [setup.md](./setup.md). Código Ruby/Rails: [rails.md](./rails.md). Estilo: [style.md](./style.md).

Na spec, `app.com` é o placeholder dos três hosts. Dev: `conectar.localhost`. Produção: `$APP_HOST`.

## Visão

SaaS em que uma organização (tenant) modela dados no navegador, publica esses modelos como tabelas no SQLite do tenant — particionadas por projeto — e gerencia registros pela UI e por uma API REST gerada, com controle de acesso por papéis.

CRUD de API ainda é trabalho repetitivo. Geradores estáticos exigem novo ciclo a cada mudança de modelo. Equipes pequenas precisam de backend utilizável, isolamento entre clientes e permissões explícitas.

Dois caminhos de acesso:

1. **Novo cliente** — landing em `app.com` → cadastro (compra depois) → a plataforma cria a organização, o SQLite do tenant e um TenantUser *owner* com o mesmo e-mail/senha usados no portal, só para o comprador entrar em `{slug}.app.com`.
2. **Tenant já existente** — login direto em `{slug}.app.com` (TenantUser). Colegas convidados no tenant não passam pelo portal.

No ambiente do tenant o usuário define projetos, entidades/atributos/relações, publica o modelo e imediatamente lista/cria/edita/exclui registros na UI (`en` e `pt-BR`) e na API REST (JWT e/ou HTTP Basic, credenciais do TenantUser), restringe ações via usuários, grupos e papéis (permissão aditiva, negada por padrão) e anexa arquivos quando o modelo tiver esse atributo.

Não há webhooks: o cliente consome a API. O portal não é o produto: é landing, cadastro, metadados da organização e, depois, planos/pagamentos. Staff opera em `admin.app.com`. Usuários do portal **não** são os usuários do tenant.

Público inicial: demonstração do TCC e equipes que prototipam um backend CRUD isolado por cliente.

Resultado esperado: aplicação no ar + código + testes que mostrem os três hosts, o cadastro que provisiona tenant + owner, modelagem dinâmica, API gerada, UI de registros, RBAC e um SQLite por organização num monolito Rails.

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
| Portal | Superfície em `app.com`: landing, cadastro, “minhas organizações”, metadados, billing futuro. |
| Admin da plataforma | Superfície em `admin.app.com` (slug **reservado**). Staff: orgs, metadados, planos, pagamentos. |
| PlatformUser | Identidade do portal (e do staff). Vive no plano de controle. **Não** é o usuário de `{slug}.app.com`. |
| TenantUser | Identidade do produto. Vive no SQLite daquele tenant. Sessão, grupos e papéis só existem ali. |
| Organização / tenant | Cliente comercial. Slug no host. **Um arquivo SQLite.** Tem N projetos. |
| Slug | Identifier do host: único na plataforma, só `[a-z0-9]`, 3–32 caracteres. Não pode ser reservado. |
| Plano de controle | SQLite **untenanted**, schema **diferente** do tenant: PlatformUsers, registro/metadados das orgs, staff, lugar futuro de planos e pagamentos. Não guarda projetos, catálogo, registros nem TenantUsers. |
| Catálogo de modelos | Metadados no SQLite do tenant, por projeto. |
| Projeto | Espaço de modelagem dentro do tenant. Identificado por `identifier` (string). Não tem banco próprio. Configura se a API aceita JWT, Basic, ou os dois. |
| Identifier | String pública na URL (projeto, modelo). Não é o id numérico. |
| Modelo | Entidade definida pelo usuário. Depois de publicado, vira tabela (namespaced pelo projeto). |
| Atributo | Campo do modelo. Arquivo é tipo de plataforma (storage), não coluna BLOB. |
| Relação | Vínculo entre modelos do mesmo projeto. v1: N:1 e 1:N. |
| Registro | Linha da tabela de um modelo publicado. |
| Publicar | Materializa/atualiza a tabela e passa a expor UI e API. Só mudanças não destrutivas no v1. |
| Recurso | Um modelo, para permissão e URL. |
| Grupo `owners` / papel `owner` | Seed do tenant: acesso total naquele ambiente (`manage` em `*`). O comprador entra nesse grupo. |
| Clone de credencial | Na criação do tenant, copia e-mail + `password_digest` do PlatformUser para um TenantUser novo. Depois as senhas **divergem**. |
| API gerada | `{slug}.app.com/api/projects/:project_identifier/:model_identifier`. TenantUser via JWT e/ou Basic (por projeto). |

No produto, “tenant” e “organização” são o mesmo cliente. No código da gem, `current_tenant` é a organização. PlatformUser e TenantUser **nunca** compartilham tabela nem sessão.

## Fora do v1

Não entra no caminho crítico. Itens **gancho** devem permanecer fáceis de acrescentar.

- Cobrança, planos, trial, gateway, páginas de pricing (**gancho:** org no plano de controle; domínio `Billing`; cadastro vira compra no portal)
- Sincronizar senha/e-mail entre portal e tenant depois do clone na criação
- Identidade única portal ↔ tenant (SSO entre `app.com` e `{slug}.app.com`)
- SSO, OAuth, SAML, 2FA (**gancho:** emissão de Session **por superfície**)
- Convite de PlatformUser como “membro da org” para usar o produto
- Webhooks HTTP de saída (**fora**, sem gancho)
- OpenAPI (**desejável**, não prioridade)
- HATEOAS, GraphQL, gRPC, SQL arbitrário na API
- Banco compartilhado com `tenant_id` entre clientes; Postgres/MySQL como datastore do tenant
- Redis/Sidekiq; Packwerk, engines, microsserviços
- Construtor de telas além do CRUD
- Relacionamento N:N (**gancho:** tipo no catálogo)
- Mudança destrutiva de schema
- Multi-região / vários hosts web compartilhando SQLite
- White-label / domínio customizado além do subdomínio
- App mobile nativo; colaboração simultânea (presença / CRDT)

## Hosts e identidades

Um monolito, **três hosts**, **dois bancos de identidade**.

```
 app.com          admin.app.com           acme.app.com
 (portal)         (staff; slug reservado) (tenant)
      │                  │                      │
      └──── plano de ────┘                      │
            controle                            │
            PlatformUser                        ▼
            orgs / metadados             SQLite do tenant
            Billing (futuro)             TenantUser, projetos,
                                         catálogo, registros
```

| Host | Superfície | Banco |
| --- | --- | --- |
| `app.com` (apex; `www` redireciona) | Portal: landing, cadastro/compra futura, “minhas organizações”, metadados | Plano de controle |
| `admin.app.com` | Staff: orgs, metadados, planos e pagamentos (gancho) | Plano de controle |
| `{slug}.app.com` | Produto: projetos, modelos, registros, RBAC, API gerada | SQLite daquele tenant |

O DNS em produção é apex + wildcard (`*.dominio`). `admin` cai no wildcard; a **aplicação** trata esse host como staff, não como tenant.

**Slugs reservados** (nunca viram tenant, nunca ganham SQLite): `www`, `admin`, `app`, `api`, `mail`, `status`, `support`, `help`, `docs`, `static`, `assets`, `cdn`, `pages`, `raspberry`.

Slug: único, `[a-z0-9]`, 3–32 caracteres. Nome de exibição pode coincidir ou ser editado depois nos metadados.

### Quem é quem

| Pessoa | Onde existe | Para que serve |
| --- | --- | --- |
| Visitante | — | Vê a landing em `app.com` |
| Dono no portal | `PlatformUser` | Cadastro/compra, lista de orgs, metadados, billing futuro |
| Staff | `PlatformUser` + papel staff | `admin.app.com` |
| Owner do produto | `TenantUser` no grupo `owners` | Usa `{slug}.app.com` com acesso total |
| Colega convidado | só `TenantUser` | Nunca aparece em `app.com` |

O mesmo e-mail pode existir como PlatformUser **e** como TenantUser em um ou N tenants. São linhas independentes. Unicidade de e-mail é **por banco**, não global.

Cookie de sessão **host-only** (sem `Domain=.app.com`). Sessão do portal é inválida no tenant e entre slugs. CSRF e reset de senha usam o host da superfície.

### Provisionamento (cadastro)

Uma unidade de trabalho. Se falhar no meio, não deixar org “meia” sem SQLite ou sem owner. Status da org no plano de controle permite retry se o job falhar.

1. Cria ou reutiliza o PlatformUser no plano de controle.
2. Cria o registro da organização (slug, `created_by_platform_user_id`, metadados).
3. `create_tenant`: arquivo SQLite + schema interno do tenant (diferente do schema do plano de controle).
4. Semeia grupo `owners`, papel `owner` com `manage` em `*` (acesso total naquele tenant).
5. Cria TenantUser com o mesmo e-mail e **cópia do `password_digest` naquele instante**; coloca-o em `owners`.
6. Resposta: link para `{slug}.app.com`. **Não** reutilizar o cookie do portal nesse host.

E-mail já existente no portal: cadastro público recusa; o PlatformUser entra e cria outra org autenticado. Cada org nova clona o digest **atual** do portal. Depois as senhas divergem. Não há FK TenantUser → PlatformUser. Não sincronizar.

Não há membership de produto no plano de controle. O vínculo “este PlatformUser criou esta org” é metadado (`created_by_platform_user_id`), não login no tenant.

### O que cada superfície não faz

- Portal: não abre projetos, não faz CRUD de registros, não emite token da API gerada.
- Admin: não é o backoffice do cliente; não lê o SQLite do tenant para CRUD de negócio. Staff não se cadastra no fluxo público.
- Apex e `admin` nunca ativam o middleware tenanted. `Platform` não autentica `{slug}.app.com`.

### Implicações (não reabrir)

- **Dois `User`.** Gerador Rails 8 duas vezes, ou um concern e duas tabelas. Controllers de sessão distintos por constraint de host.
- **Dois schemas SQLite.** Migrações untenanted ≠ migrações tenanted.
- **RBAC do produto começa no tenant.** Owners = acesso total naquele SQLite. Colaboradores = convite interno.
- **Billing fica fora do tenant.** Planos e pagamentos no plano de controle, chaveados pela organização.
- **Uma conta de portal, N tenants.** Trocar senha no portal não abre os tenants antigos com a senha nova.
- **Backup é assimétrico.** Restore do tenant devolve TenantUsers. Restore do plano de controle devolve PlatformUsers e o registry, não os arquivos dos clientes.
- **Wildcard DNS não basta.** A app precisa da lista de reservas antes de `create_tenant`.

### Dev

Apex de desenvolvimento: **`conectar.localhost`**. HTTP, porta 3000. Sem TLS, sem DNS.

| Superfície | Produção (pretendida) | Dev |
| --- | --- | --- |
| Portal | `$APP_HOST` | `http://conectar.localhost:3000` |
| Admin | `admin.$APP_HOST` | `http://admin.conectar.localhost:3000` |
| Tenant | `{slug}.$APP_HOST` | `http://{slug}.conectar.localhost:3000` |

`config.hosts` em development inclui `conectar.localhost` e `.conectar.localhost` (o padrão Rails `.localhost` só cobre **um** rótulo). Chrome, Edge e Firefox resolvem `*.localhost` → `127.0.0.1`. `curl`/Safari/resolver do Linux em geral não; health: `http://localhost:3000/up`.

## Domínios

Namespaces no código; não são gems no início. Packwerk e engines não entram no bootstrap. Reavaliar quando houver mais de um desenvolvedor ou um domínio claramente extraível.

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

- `Web` chama os outros; não guarda regra de negócio. Escolhe layout pelo host.
- `GeneratedApi` e `Records` usam `Schema` e `Access`. Não conhecem `Platform`.
- `Organizations` usa o tenant da gem e chama `Access` só **dentro** do contexto do tenant novo (seed + clone). Não copia PlatformUser por FK.
- `Schema` não chama `GeneratedApi`.
- `Platform` não consulta tabelas de negócio do tenant.
- `Access` não lê a tabela de PlatformUser. Reset de senha do tenant não usa a sessão do portal.
- `Billing` (quando existir) mora no plano de controle e pode recusar provisionar ou “criar projeto”; Records não importa o gateway.
- Um domínio não lê tabelas do outro por atalho; passa por uma fachada (método com nome de caso de uso).

| Domínio | Onde persiste |
| --- | --- |
| Platform, Organizations (registry/metadados), Billing futuro | SQLite do plano de controle (schema próprio) |
| Access, Projects, Schema, Records | SQLite do tenant (schema próprio, outro) |
| Blobs de arquivo | Active Storage (disco), referência no tenant |
| Solid Queue/Cache/Cable | SQLite da app |

## Comportamento

Atores: visitante, PlatformUser (portal), staff (`admin.app.com`), TenantUser (produto; em especial o grupo `owners`). Locale das telas: `pt-BR` e `en`. Identifiers e rotas em inglês.

### Portal (`app.com`)

- Landing / home. Páginas estáticas de pricing **depois**; v1 só a home.
- Cadastro público (v1 grátis): e-mail, senha, slug da organização.
- Login/logout e reset de senha **só deste host**.
- Área autenticada: “minhas organizações”, metadados do tenant (nome de exibição, slug imutável depois de criado, status).
- Um PlatformUser pode possuir várias organizações. Cada criação dispara um provisionamento novo.
- Staff **não** se cadastra aqui. PlatformUser comum **não** entra em `admin.app.com`.

### Tenant (`{slug}.app.com`)

- Login/logout e reset de senha **deste host**, contra TenantUser.
- Quem já tem tenant entra **direto** nesta URL.
- Convite de colegas: só aqui. O convidado **não** ganha PlatformUser. Se quiser uma org própria, cadastra-se no portal à parte.
- Home do tenant: lista de projetos.
- API gerada neste host, autenticando TenantUser.

### Admin (`admin.app.com`)

- Slug reservado: o resolvedor **não** trata como tenant.
- Só staff (PlatformUser com papel de staff, criado por seed/ops, não pelo cadastro público).
- Gerencia organizações, metadados, e o futuro de planos/pagamentos.

### Projeto

- TenantUser autorizado cria projeto: nome + **`identifier` string** único na organização.
- Não cria banco novo. Grava no SQLite do tenant.
- Criador que ainda não é tenant owner recebe papel `owner` **do projeto** (`manage` em `*`). Quem já está em `owners` do tenant já tem acesso total.
- Listar, abrir, arquivar/excluir (quem tiver permissão).
- URLs: `/projects/:identifier/...` neste host.
- API daquele projeto: flags JWT e/ou Basic (padrão: os dois).

### Modelagem

Quem tem permissão de schema no projeto (tenant owners têm):

- Cria modelo (nome de exibição + identifier).
- Atributos: texto, inteiro, decimal, booleano, data, data/hora, enumeração, referência N:1, arquivo.
- Relações N:1; o 1:N aparece na leitura. Catálogo guarda o tipo da relação (N:N depois).
- Salva rascunho e **publica**. Só então existem tabela, UI e API.

Regras v1: identifier do modelo imutável após a primeira publicação; identifier único por projeto; publicar só aceita mudanças **não destrutivas** (modelo novo, atributo opcional novo, relação N:1 nova). Proibido: remover atributo ou modelo, renomear identifier, mudar tipo, tornar obrigatório um campo que já tem nulos.

### CRUD web

`/projects/:project_identifier/:model_identifier` em `{slug}.app.com`

- Lista paginada, new/edit/show, delete com confirmação.
- Arquivo: upload na UI → Active Storage; a página mostra o anexo.
- Papéis escondem ações na UI; o servidor ainda autoriza o POST.
- Hotwire. Formulário: seletor para N:1; input de arquivo quando couber.

### Acesso (dentro do tenant)

```
TenantUser ──┬── Papéis ──── Permissões (recurso × ação)
             │
             └── Grupos ── Papéis ──── Permissões
```

- Grupo `owners` / papel `owner`: `manage` em `*` em **todo** o tenant.
- Demais: vincular TenantUsers, grupos, papéis, permissões `(recurso, ação)` por projeto.
- Recurso: identifier do modelo, `*` ou `schema` (escopo de projeto, salvo o tenant owner).
- Ação: `read | create | update | delete` (`manage` = as quatro). União libera. Sem deny explícito.
- UI e API usam o mesmo verificador.

Portal: PlatformUser autenticado só vê organizações em que é `created_by` (v1). Admin: staff vê todas. Autenticado no tenant sem permissão no projeto → 403. Modelo inexistente para quem tem acesso → 404. Sessão do portal em `{slug}.app.com` → não autenticado. Cookie HTML não autentica `/api`. PlatformUser não obtém JWT nem passa em Basic.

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
| `/signup` | cadastro + criação de tenant |
| `/login` | sessão PlatformUser |
| `/password` | reset de senha do **portal** |
| `/organizations` | minhas organizações (autenticado) |
| `/organizations/{slug}` | metadados da org (autenticado, dono) |

Sem `/projects`, sem `/api`.

### Admin — `admin.app.com`

| Caminho | Uso |
| --- | --- |
| `/login` | sessão staff |
| `/organizations` | todas as orgs, metadados |
| `/organizations/{slug}` | detalhe; ganchos de plano/pagamento |

### Tenant — `{slug}.app.com`

| Caminho | Uso |
| --- | --- |
| `/login` | sessão TenantUser |
| `/password` | reset de senha do **tenant** |
| `/` | home do tenant, lista de projetos |
| `/projects/{identifier}` | home do projeto |
| `/projects/{identifier}/models` | modelagem |
| `/projects/{identifier}/{model}` | lista de registros |
| `/projects/{identifier}/{model}/new` | criar |
| `/projects/{identifier}/{model}/{id}` | ver |
| `/projects/{identifier}/{model}/{id}/edit` | editar |
| `/projects/{identifier}/access` | usuários, grupos, papéis **deste** tenant/projeto |

### API (só no host do tenant)

| Caminho | Uso |
| --- | --- |
| `/api/tokens` | emitir JWT (e-mail/senha do TenantUser) |
| `/api/projects/{identifier}/{model}` | coleção |
| `/api/projects/{identifier}/{model}/{id}` | item |

## Isolamento

1. **Processo compartilhado** — uma app Rails, três hosts.
2. **Organização (tenant)** — arquivo SQLite distinto + prefixo de blobs no storage.
3. **Projeto** — partição lógica no mesmo arquivo (`identifier`, prefixo de tabela, RBAC).
4. **Identidade** — PlatformUser e TenantUser em schemas e bancos diferentes.

Query de negócio do tenant exige `current_tenant` (a gem deve falhar se faltar).

```
storage/
  untenanted.sqlite3          # plano de controle
  tenants/<org-tenant-id>/main.sqlite3
  tenants/<org-tenant-id>/    # blobs Active Storage, isolados
  cache, queue, cable (Solid)
```

Path exato: `database.yml` + GUIDE da gem + config do Active Storage. Volume de produção: [infra.md](./infra.md).

## API gerada

Host: `{slug}` (nunca apex, nunca `admin`). Base: `/api/projects/{project_identifier}/{model_identifier}`. Identifiers são strings. Um controlador genérico resolve o catálogo, autoriza, valida e persiste. Sem arquivos Ruby por modelo do usuário. JSON. Sem XML, sem cookie, sem HATEOAS, sem webhooks.

| Método | Caminho | Ação |
| --- | --- | --- |
| GET | `/` | listar |
| POST | `/` | criar |
| GET | `/{id}` | ler |
| PATCH | `/{id}` | atualizar |
| DELETE | `/{id}` | excluir |

`{id}` do registro pode ser o id interno do item; o que não é numérico de banco na URL é o **projeto** (e o modelo).

### Autenticação (por projeto)

Credenciais = TenantUser (e-mail/senha). PlatformUser e cookie HTML não valem. Padrão ao criar projeto: **os dois esquemas ligados**. Esquema desligado → 401 mesmo com senha correta.

| Esquema | Header / fluxo |
| --- | --- |
| JWT | `POST /api/tokens` com e-mail e senha → `Authorization: Bearer <jwt>` |
| HTTP Basic | `Authorization: Basic` + `base64(email:password)` em cada request |

`Accept: application/json`. `Content-Type: application/json` em escrita.

JWT: claims `sub` (id do TenantUser), `tenant` (slug), `exp`. Não amarrar o token a um único projeto: o path escolhe o projeto; o RBAC decide. Assinatura com `secret_key_base`. Sem refresh token e sem denylist no v1; TTL curto (na casa de **uma hora**, valor exato na task). Trocar a senha invalida Basic na hora; JWT vale até expirar. Se JWT estiver desligado no projeto, `POST /api/tokens` para usar **essa** API responde 401/404. O path de tokens pode ser do tenant: emitir o JWT se **pelo menos um** projeto tiver JWT ligado.

Basic: só faz sentido em HTTPS (produção com `force_ssl`). Cada request revalida o digest. Rate limit no endpoint de tokens **e** em Basic. 401 em JSON, não o diálogo nativo do browser como contrato. `WWW-Authenticate` pode anunciar os esquemas ligados naquele projeto.

Sem API keys, sem token opaco no banco, sem OAuth na API no v1.

### Corpo

- Escrita: chaves = identifiers dos atributos. N:1: id do registro relacionado.
- Arquivo na escrita, por atributo: `{ "filename", "content_type", "data": "<base64>" }`.
- Leitura de arquivo: `filename`, `content_type`, `byte_size`, `url` (não o base64 por padrão; não o blob no SQLite).
- Lista: envelope estável `{ "data", "meta" }` — formato exato na task da API.

| Código | Quando |
| --- | --- |
| 200 | leitura/lista/patch |
| 201 | criação |
| 204 | delete |
| 401 | sem credencial, inválida, JWT expirado, ou esquema desligado no projeto |
| 403 | autenticado sem permissão |
| 404 | modelo ou registro inexistente neste projeto |
| 409 | conflito |
| 422 | validação de schema |
| 429 | rate limit (quando existir) |

OpenAPI só se for gerado barato do catálogo. Não é prioridade.

**Não haverá webhooks.** Sem tabela de endpoints, sem worker de entrega HTTP, sem assinatura de payload para terceiros. Jobs internos (provisionar SQLite, publicar schema, Active Storage) não são webhook. Quem precisa de push faz polling.

## Schema, arquivos e evolução

Projeto e modelo na URL usam `identifier` (string), único no escopo certo. O id numérico do banco não aparece na URL pública.

Tipos v1 persistidos em coluna SQLite: texto, inteiro, decimal, booleano, data, data/hora, enumeração.

**Arquivo** não é `BLOB` SQLite. Active Storage guarda os bytes (disco em `storage/`, isolado por tenant); a tabela guarda a associação. Regras (obrigatório, MIME) no catálogo. Não usar serviço global único sem prefixo de tenant.

- **UI:** `file_field`, o controller faz `attach`.
- **API:** JSON com `filename`, `content_type` e `data` em base64. O servidor decodifica, valida tamanho/tipo e anexa.
- **Saída UI:** link ou preview. **Saída API:** metadados + URL (expirada ou autenticada).

Limites do v1 (definir na task, teto conservador): tamanho máximo por arquivo; content types (pelo menos imagens e PDF). Gateway de objeto (S3) pode substituir o disco depois sem mudar o tipo de atributo.

Relações v1: N:1 (FK no modelo filho) e o 1:N inverso na leitura/UI. N:N fica para depois (tabela de junção), sem exigir migração destrutiva dos N:1 existentes.

Evolução v1: só operações não destrutivas (modelo novo, atributo **opcional** novo, relação N:1 nova). Publicar o resto deve ser rejeitado. Dois projetos no mesmo tenant não compartilham o mesmo nome físico de tabela.

## Jobs

Solid Queue (e Solid Cache / Cable) no SQLite da app. Em produção inicial, `SOLID_QUEUE_IN_PUMA=true`. Redis/Sidekiq só se aparecer requisito que o Solid não cubra — aí é decisão nova neste arquivo.

Jobs para trabalho lento: provisionar SQLite do tenant, publicar schema, processar uploads. Não para o request de login. Job de provisionamento corre no contexto do tenant novo; **não logar `password_digest`**. Falha no meio não pode deixar org no registry sem SQLite (ou deve marcar status e permitir retry).

## Testes

Minitest para unit, integração (`ActionDispatch::IntegrationTest`) e system tests (Capybara + Selenium/headless Chrome). Fixtures Rails no início; factories só se as fixtures se tornarem um problema. Sem cobertura percentual obrigatória. CI executa `bin/rails test` e `bin/rails test:system`.

Casos negativos obrigatórios: permissão negada, tenant errado, JSON 422, cookie do portal no host do tenant, slug reservado (`admin`), staff sem tenanted, JWT expirado / tenant errado, Basic inválido, esquema de API desligado no projeto, PlatformUser na API = 401, cookie HTML em `/api`, job vazando tenant.

System test só nos fluxos da banca (criar projeto, publicar modelo, CRUD de registro), não em cada flash. A API genérica tem testes de integração por verbo HTTP e código de status.

## Fontes

Quando houver dúvida de “como o Rails faria”, o guia oficial — não blog, não tutoriais de SPA + API-only, não Apartment, não “service objects everywhere”.

- [Rails Guides](https://guides.rubyonrails.org/) (Layouts, Routing, Security, Multiple Databases, Testing, I18n, Active Storage)
- [Rails Doctrine](https://rubyonrails.org/doctrine)
- [GUIDE.md da activerecord-tenanted](https://github.com/basecamp/activerecord-tenanted/blob/main/GUIDE.md)
- [Hotwire](https://hotwired.dev/), [daisyUI](https://daisyui.com/), [Tailwind](https://tailwindcss.com/docs)
- OWASP [ASVS](https://owasp.org/www-project-application-security-verification-standard/) e [API Security Top 10](https://owasp.org/API-Security/)
- [RFC 7617 — HTTP Basic](https://datatracker.ietf.org/doc/html/rfc7617), [RFC 7519 — JWT](https://datatracker.ietf.org/doc/html/rfc7519)

Editor: Ruby LSP (Shopify), Herb (`bin/herb analyze`; `.herb.yml`; sem formatter no CI), Tailwind CSS IntelliSense. `ruby-lsp` no grupo `:development`; `herb` em `:development, :test`.
