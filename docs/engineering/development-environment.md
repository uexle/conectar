# Ambiente de desenvolvimento (e troca de máquina)

Objetivo: clonar o repositório e trabalhar. Os scripts (`bin/setup`, talvez `bin/bootstrap-os`) serão escritos na **primeira task** de engenharia. Até lá, use este guia manualmente.

## O que a máquina precisa

- Linux ou WSL2 Ubuntu 24.04 (esta referência)
- Git
- rbenv + Ruby **3.4.5** (a versão em `.ruby-version` depois do `rails new`)
- gcc, make, libssl-dev, libyaml-dev, zlib1g-dev, libsqlite3-dev, sqlite3
- Docker (só para testar a imagem ou para Kamal)
- Cursor/VS Code com Ruby LSP e Herb no WSL
- Chrome/Chromium para system tests

Não precisa: Postgres, Redis, rbenv plugin ruby-build já deve existir para instalar a versão, Node (plano atual).

## Instalação em uma máquina nova (manual)

```bash
# sistema
sudo apt-get update
sudo apt-get install -y git curl build-essential libssl-dev libyaml-dev \
  zlib1g-dev libffi-dev libsqlite3-dev sqlite3

# rbenv + ruby-build (se ainda não existirem)
git clone https://github.com/rbenv/rbenv.git ~/.rbenv
git clone https://github.com/rbenv/ruby-build.git ~/.rbenv/plugins/ruby-build
echo 'export PATH="$HOME/.rbenv/bin:$PATH"' >> ~/.bashrc
echo 'eval "$(rbenv init - bash)"' >> ~/.bashrc
exec bash

cd /caminho/do/clone
rbenv install "$(cat .ruby-version)"
rbenv local "$(cat .ruby-version)"

# projeto
gem install bundler
bin/setup          # quando existir; senão: bundle install && bin/rails db:prepare
bin/dev
```

## WSL2 — cuidados

- Abra o projeto na distro Linux. Evite editar os mesmos arquivos pelo Windows Explorer (`/mnt/c`) — SQLite e watchers sofrem.
- Não use o Node/npm instalado no Windows (`/mnt/c/Program Files/nodejs`).
- Docker: integração da distro no Docker Desktop, ou Docker Engine nativo no WSL.
- Hosts em dev (`lvh.me` resolve para 127.0.0.1):
  - `http://lvh.me:3000` — portal
  - `http://admin.lvh.me:3000` — staff (slug reservado)
  - `http://acme.lvh.me:3000` — tenant
  Configurar `config.hosts` e o resolvedor para aceitar `lvh.me`, ignorar apex/`www`/`admin`.
- `bin/dev` precisa do Foreman ou gem equivalente que o Rails já coloca; se `bin/dev` faltar, `gem install foreman` no user.

## Variáveis e credenciais locais

- `config/master.key` **não** vai para o git. Na máquina nova: copiar de um cofre pessoal ou `EDITOR=nano bin/rails credentials:edit`.
- Arquivos em `storage/` são locais; não commitar.

## Editor

Workspace recommendations (criar na primeira task, `.vscode/extensions.json`):

- `Shopify.ruby-lsp`
- extensão Herb LSP
- Tailwind CSS IntelliSense

Ruby LSP deve usar o bundle do projeto (`bundle exec ruby-lsp`), não uma gem global divergente.

Herb: diagnostics em `*.html.erb`. `bundle exec herb analyze app/views` quando a gem estiver no Gemfile.

## Verificação rápida

```bash
ruby -v
bundle exec rails -v
bin/rails test
curl -sf http://localhost:3000/up
```
