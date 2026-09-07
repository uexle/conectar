# Arquivos e storage

Atributo `file` no catálogo **não** é `BLOB` SQLite.

## Onde vive o quê

| Peça | Onde |
| --- | --- |
| Bytes do arquivo | Active Storage (disco em `storage/`, isolado por tenant) |
| Referência | associação no registro (blob id / attachment) |
| Regras (obrigatório, tipos MIME) | catálogo do modelo |

A gem tenanted integra Active Storage com o tenant atual. Não usar serviço global único sem prefixo de tenant.

## Como entra

- **UI:** `file_field`, o controller faz `attach`.
- **API:** JSON com `filename`, `content_type` e `data` em base64. O servidor decodifica, valida tamanho/tipo e anexa.

## Como sai

- UI: link ou preview.
- API: metadados + URL (expirada ou autenticada). Não devolver o arquivo em base64 no GET por padrão.

## Limites do v1 (a definir na task, com teto conservador)

- Tamanho máximo por arquivo
- Content types permitidos (pelo menos imagens e PDF, salvo decisão na task)

Gateway de objeto (S3) pode substituir o disco depois sem mudar o tipo de atributo — o volume local é o v1.
