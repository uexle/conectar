# Provisionamento

Fonte: [engineering.md](../engineering.md). Corre **depois** do cadastro, a partir do dashboard. Uma unidade de trabalho.

```mermaid
flowchart TD
  Start["Platform::User autenticado, sem org"] --> Guard{"1:1, slug livre, não reservado?"}
  Guard -->|não| Reject["422 — não cria registry"]
  Guard -->|sim| Reg["Organização pending, plan=free"]
  Reg --> File["create_tenant: SQLite + migrations"]
  File --> Seed["Organizations: owners/owner + members"]
  Seed --> Clone["Organizations::User: e-mail, nome, sobrenome, digest"]
  Clone --> Ready["status ready — URL do slug"]
  File -.->|falha| Failed["status failed — retry"]
  Seed -.->|falha| Failed
  Clone -.->|falha| Failed
```

Não reutilizar o cookie do apex no host do tenant. Não logar `password_digest`.
