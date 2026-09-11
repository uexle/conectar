# Mapa de URLs

Organização no host (`{slug}`); projeto pelo **identifier** no path. Hosts: [identity-and-hosts.md](./identity-and-hosts.md).

Na spec, `app.com` é o placeholder dos três hosts (produção: `$APP_HOST`). Dev: `conectar.localhost` ([ADR 0016](../decisions/0016-development-apex-conectar-localhost.md)). Apex e DNS de produção: [../infrastructure/vps.md](../infrastructure/vps.md). Slugs `pages` e `raspberry` são reservados.

## Portal — `app.com` (apex; `www` redireciona)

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

## Admin — `admin.app.com` (slug reservado)

| Caminho | Uso |
| --- | --- |
| `/login` | sessão staff |
| `/organizations` | todas as orgs, metadados |
| `/organizations/{slug}` | detalhe; ganchos de plano/pagamento |

Não resolve tenant; não serve o produto.

## Tenant — `{slug}.app.com`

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

## API (só no host do tenant)

| Caminho | Uso |
| --- | --- |
| `{slug}.app.com/api/tokens` | emitir JWT (e-mail/senha do TenantUser); só faz sentido se JWT estiver ligado em algum projeto |
| `{slug}.app.com/api/projects/{identifier}/{model}` | coleção (JWT e/ou Basic conforme o projeto) |
| `{slug}.app.com/api/projects/{identifier}/{model}/{id}` | item |

## Dev

`conectar.localhost` ([../engineering/development-environment.md](../engineering/development-environment.md), [ADR 0016](../decisions/0016-development-apex-conectar-localhost.md)):

- `http://conectar.localhost:3000` — portal
- `http://admin.conectar.localhost:3000` — admin
- `http://acme.conectar.localhost:3000` — tenant de exemplo
