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

Produção (não vai no git): `.env`, `config/master.key` e PEMs em `config/certs/` com os valores da environment `production`. Os `*.example` só listam nomes/formato. CD: [docs/engineering/cicd.md](./docs/engineering/cicd.md).

## Índice

| O quê | Onde |
| --- | --- |
| Produto, arquitetura, ADRs | [docs/](./docs/README.md) |
| Marca e casca | [marca](./docs/design/foundations.md) · [casca](./docs/design/ui.md) · [manual](./docs/design/preview.html) |
| Roadmap | [docs/engineering/roadmap.md](./docs/engineering/roadmap.md) |
| Branches, commits, PRs | [docs/engineering/git-workflow.md](./docs/engineering/git-workflow.md) |
| Máquina nova (SO, rbenv, WSL) | [docs/engineering/development-environment.md](./docs/engineering/development-environment.md) |
| CI e Kamal | [docs/engineering/cicd.md](./docs/engineering/cicd.md) |
| Primeiro deploy e VPS nova | [docs/infrastructure/vps.md](./docs/infrastructure/vps.md) · [`.env.example`](./.env.example) |
