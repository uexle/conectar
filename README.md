# projeto-api

SaaS Rails 8 (Hotwire + SQLite por organização). Repositório privado.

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

Produção (não vai no git): `.env`, `config/master.key` e staging em `.kamal/files/` com os valores da environment `production`. Os `*.example` só listam nomes/formato. Primeira vez local ou em produção: [docs/setup.md](./docs/setup.md).

## Índice

| O quê | Onde |
| --- | --- |
| Setup (local e produção) | [docs/setup.md](./docs/setup.md) |
| Engenharia (plataforma, features, arquitetura) | [docs/engineering.md](./docs/engineering.md) |
| Diagramas (jornadas e invariantes) | [docs/diagrams/](./docs/diagrams/) |
| Estilo (marca e casca) | [docs/style.md](./docs/style.md) · [manual](./docs/preview.html) |
| Infra (git, CI, Kamal, persistência) | [docs/infra.md](./docs/infra.md) |
| Roadmap | [docs/roadmap.md](./docs/roadmap.md) |
| Ruby e Rails | [docs/rails.md](./docs/rails.md) |
