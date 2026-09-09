# Máquina nova

Como deixar um Linux ou WSL2 Ubuntu pronto para clonar e desenvolver. Sem VPS, sem Kamal.

Ruby: a versão em `.ruby-version` (hoje **4.0.6**). Sem Postgres, Redis ou Node (plano atual, ADR 0007).

## Pacotes

```bash
sudo apt-get update
sudo apt-get install -y git curl build-essential libssl-dev libyaml-dev \
  zlib1g-dev libffi-dev libsqlite3-dev sqlite3
```

Chromium só quando for rodar `bin/rails test:system`.

## rbenv

```bash
git clone https://github.com/rbenv/rbenv.git ~/.rbenv
git clone https://github.com/rbenv/ruby-build.git ~/.rbenv/plugins/ruby-build
echo 'export PATH="$HOME/.rbenv/bin:$PATH"' >> ~/.bashrc
echo 'eval "$(rbenv init - bash)"' >> ~/.bashrc
exec bash

rbenv install "$(cat .ruby-version)"   # na pasta do clone
rbenv local "$(cat .ruby-version)"
```

## Clone e app

Passos curtos: [README.md](../../README.md). `config/master.key` não está no git — copiar de um cofre. Sem a chave de produção, `bin/rails credentials:edit` gera outra; **não** use essa em produção.

`storage/` é local; não commitar SQLite nem uploads. Deploy: [cicd.md](./cicd.md) — valores na environment `production`, não nos `*.example`.

## WSL2

- Abrir o projeto na distro Linux, não misturar com `/mnt/c`.
- Ignorar Node/npm do Windows.
- Docker: integração WSL no Docker Desktop, ou Engine nativo. `bin/dev` não precisa. **`bin/kamal deploy` precisa** (registry local `localhost:5555` + buildx).
- Hosts depois da casca de produto: `lvh.me`, `admin.lvh.me`, `{slug}.lvh.me` (porta 3000).

## Editor (WSL)

Extensões no lado Linux (workspace em `.vscode/extensions.json`):

- Ruby LSP (`Shopify.ruby-lsp`) — gem `ruby-lsp` no grupo `:development`. O add-on Rails entra sozinho.
- Herb LSP (`marcoroth.herb-lsp`) — HTML+ERB. Configuração do projeto em [`.herb.yml`](../../.herb.yml). Sem Node: o LSP vai na extensão; o CLI é `bin/herb analyze` (mesmo comando do job `lint` no CI).
- Tailwind CSS IntelliSense (`bradlc.vscode-tailwindcss`) — classes daisyUI/Tailwind em ERB.

O formatter do Herb no editor segue `.herb.yml` (experimental). O CI **não** formata: só `bin/herb analyze`. Linter e correção no save estão ligados.

Conferir ERB: `bin/herb analyze`

## Conferir

```bash
ruby -v
bundle exec rails -v
bin/herb analyze
bin/rails test
curl -sf http://localhost:3000/up
```
