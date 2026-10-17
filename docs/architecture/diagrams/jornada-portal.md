# Jornada do portal

Fonte: [hosts-and-modules.md](../hosts-and-modules.md). Um `Platform::User`, um ambiente, no v1.

```mermaid
flowchart TD
  LP["Landing /"] --> CTA{"Sessão no apex?"}
  CTA -->|não| Auth["/login ou /signup<br/>nome, sobrenome, e-mail, senha"]
  Auth --> Dash["/dashboard"]
  CTA -->|sim| Dash
  Dash --> Acc["/dashboard/account<br/>locale en | pt-BR"]
  Dash --> Plan["Planos — teste (default) e padrão"]
  Dash --> Org["/dashboard/organization"]
  Org --> Env{"Já tem organização?"}
  Env -->|não| Create["Nome de exibição + slug"]
  Create --> Job["status requested"]
  Job --> Ready["success — link abre {slug} em nova aba"]
  Env -->|requested / canceling / processing| Job
  Env -->|error / canceled + 1h| Create
  Env -->|success| Ready
```

Fora deste fluxo: páginas dedicadas `/pricing` e docs (a landing já tem teaser `/#pricing` + `/#documentation`), checkout, pedido do plano padrão, segundo ambiente, host `dashboard.`.
