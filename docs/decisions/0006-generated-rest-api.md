# 0006. API REST gerada dinamicamente

- Status: aceita
- Data: 2026-09-05
- Atualizado: 2026-09-05 (auth JWT + Basic; sem webhooks)

## Contexto

A API deve existir quando o modelo é publicado, sem gerar código Ruby por modelo e sem reiniciar o processo. Mesmo CRUD e as mesmas permissões da UI. HATEOAS está fora.

## Decisão

- Prefixo: `/api/projects/:project_identifier/:model_identifier` no host `{slug}` do tenant (nunca apex, nunca `admin`). Autentica TenantUser via JWT e/ou Basic ([ADR 0014](./0014-generated-api-authentication.md)).
- Sem webhooks de saída ([ADR 0015](./0015-no-outbound-webhooks.md)).
- Coleção: `GET` lista, `POST` cria.
- Item: `GET`, `PATCH`, `DELETE`. `PUT` opcional; v1 pode só `PATCH`.
- JSON. Sem XML no v1.
- Identifiers na URL: strings estáveis, não o id numérico do banco.
- Um controlador genérico resolve o catálogo do projeto, autoriza, valida e persiste. Sem arquivos Ruby por modelo do usuário.
- Erros HTTP uniformes (401, 403, 404, 409, 422, 500).
- Atributo arquivo: o blob **não** vai no JSON como binário cru no SQLite. No write, o cliente manda metadados + **base64** (ou upload multipart na UI). O servidor grava no Active Storage e persiste a referência. No read, devolve URL autenticada ou metadados + URL, não o blob inline por padrão.
- **OpenAPI:** desejável se der para gerar do catálogo com pouco esforço. Não é prioridade e pode ficar fora do escopo. Não bloquear o CRUD.
- Sem links HATEOAS.

A UI HTML não é cliente dessa API.

## Consequências

- Mudança aditiva de schema não exige deploy.
- Documentação automática, se vier, tem que nascer do mesmo catálogo — senão mente.
- Cliente externo só puxa a API; o CRUD não notifica URL de terceiro.

## Fontes

- [Rails routing](https://guides.rubyonrails.org/routing.html)
- [Active Storage Overview](https://guides.rubyonrails.org/active_storage_overview.html)
- [OpenAPI Specification](https://spec.openapis.org/oas/latest.html) (referência se a geração entrar)
