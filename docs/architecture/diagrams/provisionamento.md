# Provisionamento

Fonte: [hosts-and-modules.md](../hosts-and-modules.md). Corre **depois** do cadastro, a partir do dashboard. Sempre um job assíncrono.

```mermaid
flowchart TD
  Start["Sem org — não solicitado"] --> Create["Create: name + slug"]
  Create --> Guard{"1:1, slug livre, não reservado?"}
  Guard -->|não| Reject["422"]
  Guard -->|sim| Req["status requested — job na fila"]
  Req --> Cancel{"User cancelou?"}
  Cancel -->|sim| Canceling["status canceling"]
  Req --> JobStart["Job inicia"]
  Canceling --> JobStart
  JobStart --> Check{"Ainda canceling?"}
  Check -->|sim| Canceled["status canceled — retry em 1h"]
  Check -->|não| Proc["status processing"]
  Proc --> File["create_tenant"]
  File --> Seed["owners / members + clone"]
  Seed --> Ok["status success"]
  File -.->|falha| Err["status error — retry em 1h"]
  Seed -.->|falha| Err
```

Cancelar **não** remove o job. A partir de `processing` não dá para cancelar. Slug só abre em `success`.
