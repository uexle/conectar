# Infraestrutura — visão

Um único serviço web (container Rails) atrás do kamal-proxy. Sem cluster, sem Postgres gerenciado, sem Redis no v1.

- **App:** Puma, Solid Queue in-process
- **Disco:** volume SQLite (plano de controle + um arquivo por tenant) e blobs Active Storage
- **DNS:** apex (portal) + wildcard `*.dominio` (tenants e `admin`)
- **TLS:** Cloudflare (proxy) + Origin Certificate no kamal-proxy; Full (strict) depois do cert na origem
- **Imagens:** registry local do Kamal (`localhost:5555` no operador; túnel até a VM)

Kamal: [deploy.md](./deploy.md). Servidor: [vps.md](./vps.md). Env: [`.env.example`](../../.env.example). CD: [../engineering/cicd.md](../engineering/cicd.md). Decisão: [ADR 0010](../decisions/0010-cicd-and-deploy.md).
