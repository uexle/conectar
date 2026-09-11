# 0016. Apex de desenvolvimento: conectar.localhost

- Status: aceita
- Data: 2026-09-10

## Contexto

A spec usa `app.com` como placeholder dos três hosts ([ADR 0013](./0013-portal-admin-tenant-identity.md)). Em desenvolvimento o stand-in era `lvh.me`. Produção pretendida: `conectar.com`, `admin.conectar.com`, `{slug}.conectar.com`.

`.dev` está em HSTS preload (HTTPS obrigatório, mkcert). Subdomínio de `localhost` no resolver do SO muitas vezes falha; Chrome/Edge/Firefox resolvem `*.localhost` → `127.0.0.1` sem DNS.

## Decisão

Apex de **desenvolvimento**: **`conectar.localhost`**. HTTP na porta 3000. Sem TLS local, sem DNS, sem `/etc/hosts` para o browser Chromium/Firefox.

| Superfície | Produção (pretendida) | Dev |
| --- | --- | --- |
| Portal | `conectar.com` | `http://conectar.localhost:3000` |
| Admin | `admin.conectar.com` | `http://admin.conectar.localhost:3000` |
| Tenant | `{slug}.conectar.com` | `http://{slug}.conectar.localhost:3000` |

Produção continua `$APP_HOST` (na spec, o placeholder `app.com`). Cookie host-only.

`config.hosts` em development inclui `conectar.localhost` e `.conectar.localhost` (o padrão Rails `.localhost` só cobre **um** rótulo: `conectar.localhost` passa, `admin.conectar.localhost` não).

## Consequências

- `default_url_options` locais: host `conectar.localhost`, porta 3000.
- Request/Minitest usam o header `Host`; não precisam resolver o nome.
- `curl`/Safari/resolver do Linux podem não resolver `*.conectar.localhost`. Health: `http://localhost:3000/up`. Browser: Chrome/Edge/Firefox.
- Basic da API no dev: `http://*.conectar.localhost`.

## Fontes

- [RFC 6761 — localhost](https://www.rfc-editor.org/rfc/rfc6761.html)
- [Rails: configuring `config.hosts`](https://guides.rubyonrails.org/configuring.html#actiondispatch-hostauthorization)
