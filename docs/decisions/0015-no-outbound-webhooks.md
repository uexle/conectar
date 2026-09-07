# 0015. Sem webhooks de saída

- Status: aceita
- Data: 2026-09-05

## Contexto

A API gerada já é o canal de integração: o cliente **puxa** recursos. Webhook de saída seria o inverso (HTTP POST para uma URL do tenant quando um registro muda). Isso pede cadastro de URLs, HMAC, fila, retry, proteção SSRF e logs de entrega — produto de integração, não o núcleo.

## Decisão

**Não haverá webhooks.** Nem no v1 nem como gancho a construir “quase”. Sem tabela de endpoints, sem worker de entrega HTTP, sem assinatura de payload para terceiros.

Jobs internos (provisionar SQLite, publicar schema, Active Storage) continuam sendo Solid Queue. Isso não é webhook.

Integração externa no v1 = REST gerada (JWT e/ou Basic). Quem precisa de push faz polling.

## Consequências

- CRUD de registro não dispara HTTP para fora.
- Não reservar rotas `/webhooks` nem domínio `Webhooks`.
- Se no futuro o produto mudar, será ADR novo, não um “ligar o gancho”.

## Fontes

- Contrato da API: [0006](./0006-generated-rest-api.md), [0014](./0014-generated-api-authentication.md)
