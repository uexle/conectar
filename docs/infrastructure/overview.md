# Infraestrutura — visão

Um único serviço web (container Rails) atrás do kamal-proxy. Sem cluster, sem Postgres gerenciado, sem Redis no v1.

Componentes:

- **App:** Puma, eventual Solid Queue in-process
- **Disco:** volume com SQLite (plano de controle + um arquivo por tenant) e blobs Active Storage
- **DNS:** apex (portal) + wildcard `*.dominio` (tenants e `admin`) → IP do VPS. `admin` é slug reservado na app, não um tenant.
- **TLS:** Cloudflare (proxy laranja) + Origin Certificate no kamal-proxy; Full (strict) depois do cert na origem. Sem Let's Encrypt wildcard.
- **Registro de imagens:** GHCR
- **CI:** GitHub Actions

O detalhe de arquivos Kamal nasce no `rails new`. A direção está no [ADR 0010](../decisions/0010-cicd-and-deploy.md) e em [deploy.md](./deploy.md). IP, DNS e secrets de origem: pasta `local/` na máquina do operador (não entra no GitHub).
