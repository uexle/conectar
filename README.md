# conectar

SaaS Rails 8 (Hotwire + SQLite por organização). Marca: **conectar**.

- Documentação: [docs/README.md](./docs/README.md)
- Agentes: [AGENTS.md](./AGENTS.md)
- Licença: [MIT](./LICENSE) · terceiros: [NOTICE](./NOTICE) · citar: [CITATION.cff](./CITATION.cff)
- Segurança: [SECURITY.md](./SECURITY.md)

## Rodar (já tem Ruby e o clone)

```bash
git clone https://github.com/uexle/conectar.git conectar
cd conectar
rbenv local "$(cat .ruby-version)"
# config/master.key não está no git. Sem a chave de produção,
# bin/rails credentials:edit gera outra; não use essa em produção.
bin/setup --skip-server
bin/dev
```

- Portal: http://conectar.localhost:3000
- Admin: http://admin.conectar.localhost:3000
- Tenant de exemplo: http://acme.conectar.localhost:3000
- Health: http://localhost:3000/up
- API (Postman): `postman/conectar.postman_collection.json` + environment `postman/conectar.local.postman_environment.json`

Testes: `bin/rails test`

Produção (não vai no git): `.env`, `config/master.key` e staging em `.kamal/files/` com os valores da environment `production`. Os `*.example` só listam nomes/formato. Primeira vez local ou em produção: [docs/guides/setup.md](./docs/guides/setup.md).
