# projeto-api

SaaS Rails 8 (Hotwire + SQLite por organização). Repositório privado. Marca: **conectar**.

Instruções para agentes: [AGENTS.md](./AGENTS.md).

## Rodar (já tem Ruby e o clone)

```bash
git clone git@github.com:uexle/projeto-api.git
cd projeto-api
rbenv local "$(cat .ruby-version)"
# copie config/master.key de um cofre; não está no git
bin/setup --skip-server
bin/dev
```

- Portal: http://conectar.localhost:3000
- Admin: http://admin.conectar.localhost:3000
- Tenant de exemplo: http://acme.conectar.localhost:3000
- Health: http://localhost:3000/up

Testes: `bin/rails test`

Produção (não vai no git): `.env`, `config/master.key` e staging em `.kamal/files/` com os valores da environment `production`. Os `*.example` só listam nomes/formato. Primeira vez local ou em produção: [docs/guides/setup.md](./docs/guides/setup.md).

## Índice

| O quê | Onde |
| --- | --- |
| Índice completo da documentação | [docs/README.md](./docs/README.md) |
| Quando atualizar docs | [docs/MAINTENANCE.md](./docs/MAINTENANCE.md) |
| Setup (local e produção) | [docs/guides/setup.md](./docs/guides/setup.md) |
| Infra (git, CI, Kamal, commits/PRs) | [docs/guides/infra.md](./docs/guides/infra.md) |
| Arquitetura (visão, hosts, módulos) | [docs/architecture/](./docs/architecture/) |
| Produto (roadmap e comportamento) | [docs/product/](./docs/product/) |
| Estilo (marca e casca) | [docs/reference/style.md](./docs/reference/style.md) · [manual](./docs/reference/preview.html) |
| Ruby e Rails | [docs/reference/rails.md](./docs/reference/rails.md) |
