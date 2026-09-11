# 0014. Autenticação da API gerada: JWT e HTTP Basic

- Status: aceita
- Data: 2026-09-05

## Contexto

A UI Hotwire autentica por cookie. A API gerada é outro cliente: scripts, backends, ferramentas. Token opaco no banco (lookup a cada request) foi considerado e descartado. As credenciais têm que ser as do **TenantUser** daquele SQLite — não as do portal.

O tenant tem N projetos. Cada um expõe a sua API. JWT e Basic resolvem clientes diferentes (SPA/mobile vs `curl`/integração simples).

## Decisão

A API gerada oferece **dois esquemas**, ambos com e-mail e senha do TenantUser (`has_secure_password` no SQLite do tenant):

| Esquema | Como |
| --- | --- |
| **JWT** | `POST /api/tokens` no host `{slug}` com e-mail/senha; resposta = Bearer de curta duração. Requests seguintes: `Authorization: Bearer <jwt>`. |
| **HTTP Basic** | Cada request: `Authorization: Basic` + `base64(email:password)`. Sem token persistido. |

O projeto escolhe aceitar JWT, Basic, ou os dois. “Projeto” aqui é o espaço de modelagem do tenant ([glossário](../product/glossary.md)), não o repositório Rails. Padrão ao criar projeto: **os dois ligados**. Desligar um faz o servidor recusar aquele esquema com 401, mesmo com senha certa.

Regras comuns:

- Só no host do tenant. Apex e `admin` não emitem token nem aceitam Basic da API.
- PlatformUser **nunca** autentica a API, mesmo com o mesmo e-mail.
- Cookie de sessão HTML **não** autentica `/api/*`.
- A UI Hotwire **não** usa JWT nem Basic.
- Mesmo verificador de autorização da UI (RBAC) depois que a identidade é um TenantUser.
- JWT: claims `sub` (id do TenantUser), `tenant` (slug), `exp`. Não amarrar o token a um único projeto: o path escolhe o projeto; o RBAC decide. Assinatura com o secret da app (`secret_key_base`). Sem refresh token e sem denylist no v1; TTL curto (na casa de **uma hora**, valor exato na task). Trocar a senha invalida Basic na hora; JWT vale até expirar.
- Basic: só faz sentido em HTTPS (produção com `force_ssl`). Cada request revalida o digest. Rate limit no endpoint de tokens **e** em Basic (senha na rede o tempo todo).
- 401 em JSON, não o diálogo nativo do browser como contrato. `WWW-Authenticate` pode anunciar os esquemas ligados naquele projeto.
- Sem API keys, sem token opaco no banco, sem OAuth na API no v1.

Se JWT estiver desligado no projeto, `POST /api/tokens` para usar **essa** API responde 401/404. O path de tokens pode ser do tenant (um user, vários projetos): emitir o JWT se **pelo menos um** projeto do tenant tiver JWT ligado; a request ao recurso ainda respeita o flag daquele projeto.

## Consequências

- Dois autenticadores na borda de `GeneratedApi`; `Access` só vê TenantUser já resolvido.
- Testes: JWT válido / expirado / tenant errado; Basic certo/errado; esquema desligado no projeto; PlatformUser recusado; cookie HTML recusado em `/api`.
- Logs sem header `Authorization` e sem senha.
- Cliente Basic em `http://*.conectar.localhost` no desenvolvimento é aceitável; produção não.
- Revogação imediata de JWT não existe no v1 (esperar o `exp` ou girar `secret_key_base`, que derruba todos).

## Fontes

- [RFC 7617 — HTTP Basic](https://datatracker.ietf.org/doc/html/rfc7617)
- [RFC 7519 — JWT](https://datatracker.ietf.org/doc/html/rfc7519)
- [OWASP API Security Top 10](https://owasp.org/API-Security/)
- [Rails security guide](https://guides.rubyonrails.org/security.html)
