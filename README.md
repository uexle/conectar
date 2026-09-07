# projeto-api

SaaS Rails 8 (Hotwire + SQLite por organização). Spec: [`docs/`](./docs/README.md). Roadmap: [`docs/engineering/roadmap.md`](./docs/engineering/roadmap.md).

Não precisa de Postgres, Redis nem Node para desenvolver.

## Dependências (máquina de desenvolvimento)

| Item | Versão / notas |
| --- | --- |
| SO | Linux ou WSL2 Ubuntu |
| Ruby | **4.0.6** (`.ruby-version`) via rbenv |
| Bundler | vem com a Ruby |
| SQLite | `libsqlite3-0`; `libsqlite3-dev` + `sqlite3` CLI ajudam |
| Git | qualquer recente |
| Docker | só para imagem/Kamal, não para `bin/dev` |
| Chromium | só quando for rodar system tests |

Pacotes Ubuntu:

```bash
sudo apt-get update
sudo apt-get install -y git curl build-essential libssl-dev libyaml-dev \
  zlib1g-dev libffi-dev libsqlite3-dev sqlite3
```

rbenv (se ainda não existir):

```bash
git clone https://github.com/rbenv/rbenv.git ~/.rbenv
git clone https://github.com/rbenv/ruby-build.git ~/.rbenv/plugins/ruby-build
echo 'export PATH="$HOME/.rbenv/bin:$PATH"' >> ~/.bashrc
echo 'eval "$(rbenv init - bash)"' >> ~/.bashrc
exec bash
rbenv install 4.0.6
```

## Máquina nova (clonar e subir)

```bash
git clone git@github.com:<user>/projeto-api.git
cd projeto-api
rbenv local 4.0.6
```

Copie `config/master.key` de um cofre pessoal (não está no git). Sem a chave, `bin/rails credentials:edit` gera outra — **não** use essa outra em produção.

```bash
bin/setup --skip-server
bin/dev
```

- App: http://localhost:3000
- Health: http://localhost:3000/up → deve ser 200
- Mais tarde (três hosts): http://lvh.me:3000 , http://admin.lvh.me:3000 , http://acme.lvh.me:3000

Testes: `bin/rails test`

Detalhe de WSL/editor: [`docs/engineering/development-environment.md`](./docs/engineering/development-environment.md).

## Variáveis

Nada obrigatório no shell para desenvolvimento. SQLite é arquivo em `storage/` (gitignored).

| Nome | Onde | Uso |
| --- | --- | --- |
| — | `config/master.key` | descriptografa `config/credentials.yml.enc` |
| `RAILS_ENV` | opcional | default `development` |
| `PORT` | opcional | default `3000` (`bin/dev`) |
| `RAILS_MASTER_KEY` | produção / CI | mesmo valor do `master.key` |
| `SSH_PRIVATE_KEY` | GitHub Secret | SSH da VPS (Kamal) |
| `KAMAL_REGISTRY_PASSWORD` | GitHub Secret | GHCR (`GITHUB_TOKEN` com `packages: write`) |
| origin cert / key | GitHub Secret | TLS Cloudflare → kamal-proxy (depois do 1º deploy) |

IP do servidor: `config/deploy.yml` (`servers.web`). Trocar o placeholder quando a VM existir.

## Deploy (depois da VPS)

Direção: [`docs/engineering/cicd.md`](./docs/engineering/cicd.md), [`docs/infrastructure/deploy.md`](./docs/infrastructure/deploy.md), [ADR 0010](./docs/decisions/0010-cicd-and-deploy.md).

Resumo:

1. CI verde em `main`.
2. Preencher IP, `builder.arch: arm64` (já no `deploy.yml`), volume `storage/`, proxy com origin cert — **sem** `host:` único.
3. Secrets no repositório GitHub (tabela acima).
4. Primeiro deploy: `workflow_dispatch` (ou `bin/kamal deploy` da sua máquina).
5. Conferir `https://<apex>/up` 200; só então ligar deploy automático em `main`.

## VPS nova (preencher após o primeiro deploy)

Passos com IDs, DNS e certificado desta conta ficam em `local/README.md` **nesta máquina** (fora do git). Quando a Ampere existir e o primeiro deploy passar, documentar aqui o mínimo reproduzível:

- [ ] Shape / região / imagem
- [ ] Firewall 22/80/443 (VCN + iptables na Ubuntu)
- [ ] DNS apex + wildcard (Cloudflare, proxy laranja)
- [ ] Origin Certificate no kamal-proxy; SSL Full (strict)
- [ ] `config.hosts` de produção
- [ ] Backup do volume Docker `projeto_api_storage`

Até lá, não rode `kamal deploy` contra o IP de exemplo.

## GitHub (depois de revisar esta base)

Repositório **privado**, nome `projeto-api`:

```bash
gh repo create projeto-api --private --source=. --remote=origin
git push -u origin main
```

Não envie `config/master.key`, `local/` nem `storage/*.sqlite3`.

## Commits e PRs

Commits: Conventional Commits (`feat:`, `fix:`, `chore:`, `docs:`, `ci:`). PRs: título em inglês começando com verbo (`Add`, `Fix`, `Update`).
