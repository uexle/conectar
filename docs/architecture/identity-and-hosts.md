# Identidade e hosts

Três entradas HTTP, dois conjuntos de usuários, dois schemas de SQLite. Detalhe normativo: [ADR 0013](../decisions/0013-portal-admin-tenant-identity.md).

```
  app.com                admin.app.com              acme.app.com
  (portal)               (staff, slug reservado)    (tenant)
       │                        │                         │
       └──────── plano de ──────┘                         │
                 controle                                 │
                 schema próprio                           │
                 PlatformUser, orgs,                      │
                 metadados, Billing futuro                │
                                                          ▼
                                                 SQLite do tenant
                                                 schema próprio
                                                 TenantUser, projetos,
                                                 modelos, registros
```

O DNS em produção é apex + wildcard (`*.dominio`). `admin` cai no wildcard como qualquer slug; a **aplicação** trata esse host como staff, não como tenant. Um registro DNS mais específico (ex.: GitHub Pages) pode ocupar o slug `pages`; `pages` e `raspberry` são reservados na app.

## Quem é quem

| Pessoa | Onde existe | Para que serve |
| --- | --- | --- |
| Visitante | — | Vê a landing em `app.com` |
| Dono no portal | `PlatformUser` | Cadastro/compra, lista de orgs, metadados, billing futuro |
| Staff | `PlatformUser` + papel staff | `admin.app.com` |
| Owner do produto | `TenantUser` no grupo `owners` | Usa `{slug}.app.com` com acesso total |
| Colega convidado | só `TenantUser` | Nunca aparece em `app.com` |

Na criação do tenant o owner interno é um **clone pontual** de e-mail e hash de senha. Depois as senhas andam sozinhas.

O mesmo endereço de e-mail pode existir como PlatformUser **e** como TenantUser em um ou N tenants. São linhas independentes. Unicidade de e-mail é **por banco** (portal; cada tenant), não global na plataforma.

## Dois caminhos de acesso

1. **Ainda não tem organização** — `app.com` → cadastro (depois: compra) → provisiona tenant → o comprador entra em `{slug}.app.com` com o TenantUser recém-criado.
2. **Já tem tenant** — `{slug}.app.com` / login. Owner e demais usuários do produto não passam pelo portal.

Quem foi só convidado no tenant e quiser **outra** organização precisa cadastrar-se no portal. Ter um TenantUser em `acme` não dá conta em `app.com`.

## Provisionamento (cadastro)

1. POST no portal: e-mail, senha, slug (`[a-z0-9]`, 3–32, único, não reservado). Nome de exibição pode ser o slug ou um campo à parte nos metadados.
2. Plano de controle: PlatformUser (se o e-mail for novo) + organização (`created_by_platform_user_id`).
3. `create_tenant` + schema interno do tenant (não é o schema do plano de controle).
4. Seed: grupo `owners`, papel `owner`, `manage` em `*`.
5. TenantUser clone + vínculo com o grupo `owners`.
6. Resposta: link para `{slug}.app.com`. **Não** reutilizar o cookie do portal nesse host.

E-mail já existente no portal: cadastro público recusa; o PlatformUser entra e cria outra org autenticado. Cada org nova clona o digest **atual** do portal para um TenantUser daquele SQLite.

Unidade de trabalho: registry + arquivo + seed + clone. Status da org no plano de controle permite retry se o job falhar no meio ([ADR 0008](../decisions/0008-background-jobs.md)).

## Cookies e mailers

Sessão **sem** `Domain=.app.com`. Cada host tem a sua. CSRF e reset de senha usam o host da superfície. Mailer de “esqueci a senha” do portal não aponta para `{slug}.app.com`.

## O que o portal não faz

Não abre projetos, não faz CRUD de registros, não emite token da API gerada. Isso é `{slug}.app.com`.

## O que o admin não faz

Não é o backoffice do cliente. Não lê o SQLite do tenant para CRUD de negócio. Opera metadados, status, e o futuro de planos/pagamentos no plano de controle. Staff não se cadastra no fluxo público.

## Implicações (para não reabrir a decisão)

- **Dois `User`.** Gerador Rails 8 duas vezes, ou um concern e duas tabelas. Controllers de sessão distintos por constraint de host.
- **Dois schemas SQLite.** Migrações untenanted ≠ migrações tenanted. `users` no portal não é a mesma tabela `users` do tenant.
- **RBAC do produto começa no tenant.** Não há “membro da org” no plano de controle para usar o app. Owners = acesso total naquele SQLite. Colaboradores = convite interno.
- **Billing fica fora do tenant.** Planos e pagamentos no plano de controle, chaveados pela organização. Records nunca importa gateway.
- **Uma conta de portal, N tenants.** Cada criação gera arquivo + owner clone. Trocar senha no portal não abre os tenants antigos com a senha nova.
- **Backup é assimétrico.** Restore do tenant devolve TenantUsers (e as senhas deles). Restore do plano de controle devolve PlatformUsers e o registry, não os arquivos dos clientes.
- **Wildcard DNS não basta.** A app precisa da lista de reservas antes de `create_tenant`.
- **Testes de borda são parte do desenho:** cookie cruzado, slug `admin`, staff sem tenanted, PlatformUser na API gerada = 401, JWT/Basic conforme o projeto.
