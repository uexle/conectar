# Contrato da API gerada

Host: `{slug}.dominio` (nunca o apex, nunca `admin`)  
Base: `/api/projects/{project_identifier}/{model_identifier}`

Identifiers são strings, não ids numéricos.

## Operações (v1)

| Método | Caminho | Ação |
| --- | --- | --- |
| GET | `/` | listar |
| POST | `/` | criar |
| GET | `/{id}` | ler |
| PATCH | `/{id}` | atualizar |
| DELETE | `/{id}` | excluir |

`{id}` do registro pode ser o id interno do item na tabela do modelo; o que não é numérico de banco na URL é o **projeto** (e o modelo).

## Headers

Autenticação **por projeto** ([ADR 0014](../decisions/0014-generated-api-authentication.md)). Credenciais = TenantUser (e-mail/senha). PlatformUser e cookie HTML não valem.

| Esquema | Header / fluxo |
| --- | --- |
| JWT | `POST /api/tokens` com e-mail e senha → `Authorization: Bearer <jwt>` |
| HTTP Basic | `Authorization: Basic` + `base64(email:password)` em cada request |

`Accept: application/json`  
`Content-Type: application/json` em escrita

Esquema desligado naquele projeto → 401 mesmo com senha correta.

## Corpo

- Escrita: chaves = identifiers dos atributos. N:1: id do registro relacionado.
- Arquivo na escrita, por atributo:

```json
{
  "photo": {
    "filename": "plan.png",
    "content_type": "image/png",
    "data": "<base64>"
  }
}
```

- Leitura de arquivo: `filename`, `content_type`, `byte_size`, `url` (não o base64 por padrão; não o blob no SQLite).
- Lista: envelope estável `{ "data", "meta" }` — formato exato na task da API.

## Status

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

Sem cookie. Sem HATEOAS. Sem webhooks. OpenAPI só se for gerado barato do catálogo. Identidade da API é **TenantUser**.
