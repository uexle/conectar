# Setup

Primeira vez na máquina de desenvolvimento e primeira vez em produção. Depois disso, o [README](../../README.md) basta para subir o app; git e CD: [infra.md](./infra.md).

Ruby: a versão em `.ruby-version`. Sem Postgres, Redis ou Node. `config/master.key` não está no git. Sem a chave de produção, `bin/rails credentials:edit` gera outra; **não** use essa em produção. `storage/` é local; não commitar SQLite nem uploads.

Segredos só em credentials ou env; nunca neste arquivo nem no README.

## Máquina nova (local)

Linux. Sem VPS, sem Kamal. `tmux` é opcional: dá ao painel da esteira a sessão única entre chats; sem ele, o painel roda em primeiro plano num terminal.

```bash
sudo apt-get update
sudo apt-get install -y git curl build-essential libssl-dev libyaml-dev \
  zlib1g-dev libffi-dev libsqlite3-dev sqlite3
```

Chromium só quando for rodar `bin/rails test:system`.

```bash
git clone https://github.com/rbenv/rbenv.git ~/.rbenv
git clone https://github.com/rbenv/ruby-build.git ~/.rbenv/plugins/ruby-build
echo 'export PATH="$HOME/.rbenv/bin:$PATH"' >> ~/.bashrc
echo 'eval "$(rbenv init - bash)"' >> ~/.bashrc
exec bash

rbenv install "$(cat .ruby-version)"   # na pasta do clone
rbenv local "$(cat .ruby-version)"
```

```bash
git clone git@github.com:uexle/projeto-api.git conectar
cd conectar
rbenv local "$(cat .ruby-version)"
# config/master.key não está no git; não copies a de produção
bin/setup --skip-server
# bin/setup liga git config core.hooksPath .githooks (RuboCop no push)
bin/dev
```

- Portal: http://conectar.localhost:3000
- Admin: http://admin.conectar.localhost:3000
- Tenant de exemplo: http://acme.conectar.localhost:3000
- Health: http://localhost:3000/up
- Catálogo de componentes (só development): http://conectar.localhost:3000/lookbook. ([style.md](../reference/style.md))
- API (Postman): importar `postman/conectar.postman_collection.json` e o environment `postman/conectar.local.postman_environment.json` (seleccionar **conectar local**; `email`/`password` = owner do tenant)

Testes: `bin/rails test`. Push: o hook corre o lint do job `checks` do CI (`bin/rubocop` e `bin/herb analyze`); se já clonou sem `bin/setup`, `git config core.hooksPath .githooks`.

Extensões (`.vscode/extensions.json`): Ruby LSP (`Shopify.ruby-lsp`), Herb LSP (`marcoroth.herb-lsp`), Tailwind CSS IntelliSense (`bradlc.vscode-tailwindcss`). Formatter Herb no editor (experimental); CI só `bin/herb analyze`. Dev Server: `bin/dev-herb`.

### Hosts locais

Apex: **`conectar.localhost`**. HTTP, porta 3000. Sem TLS, sem DNS. Chrome, Edge e Firefox resolvem `*.localhost` → `127.0.0.1`. Se o resolver da máquina não resolver:

```
127.0.0.1 conectar.localhost
127.0.0.1 admin.conectar.localhost
127.0.0.1 acme.conectar.localhost
```

Health: `http://localhost:3000/up`.

```bash
ruby -v
bundle exec rails -v
bin/herb analyze
bin/rails test
curl -sf http://localhost:3000/up
```

## Primeira vez em produção

Uma VM Ampere (arm64), Ubuntu, Docker. Sem segundo host web, sem LB. `ubuntu` = bootstrap (sudo). `deploy` = Kamal e CD (sem sudo).

Produção (não vai no git): `.env`, `config/master.key` e staging em `.kamal/files/` (PEMs + `connectar_staff_password`) com os valores da environment `production`. Os `*.example` em `.kamal/files/` só listam nomes/formato.

### Ordem (VM nova)

1. Provisionar **arm64** (mesmo arch da imagem). Security list 22/80/443. Nesta Ubuntu Oracle o iptables do SO ainda rejeita 80/443 — rode `script/vm-firewall.sh` como `ubuntu`. Não habilitar UFW.
2. Chave: `ssh-keygen -t ed25519 -C conectar-deploy`. Pública no `ubuntu` da VM. `~/.ssh/config`: `User deploy`, `HostName` = `KAMAL_HOST`.
3. Origin CA no painel Cloudflare (apex + `*.dominio`) → `.kamal/files/origin.pem` e `origin-key.pem` (modelos `*.pem.example`). SSL **Full** até `/up` 200; depois **Full (strict)**. Nunca Flexible. Token de DNS não emite Origin CA.
4. Environment `production`: Variables (`KAMAL_HOST`, `APP_HOST`, …) e Secrets — incluir **`CONNECTAR_STAFF_PASSWORD`** (e opcionalmente `CONNECTAR_STAFF_EMAIL`). No operador: o mesmo em `.env` + `.kamal/files/connectar_staff_password`. Sem copiar `.env.example`.
5. `bin/kamal setup` (Docker na VM) e `script/create-deploy-user.sh` se `deploy` ainda não existir.
6. DNS no painel: A `@` e A `*` proxied para `KAMAL_HOST`; CNAME `www` → apex. **Depois** do kamal-proxy em 443. Não mexer em MX, SPF, `pages` nem túneis já existentes.
7. `https://$APP_HOST/up` → 200. Volume Docker **começa vazio** — o boot faz `db:prepare` + seed do staff com a senha do Secret. Restaurar backup de `storage/` se for a mesma produção. Só então desligar a VM antiga.

No Cloudflare, mantenha [Email Address Obfuscation](https://developers.cloudflare.com/waf/tools/scrape-shield/email-address-obfuscation/) **desligado** em Security Settings: conteúdo carregado por Turbo pode chegar depois da execução do script de decodificação e exibir `[email protected]`. Se a opção voltar a ser ligada, envolva o e-mail que precisa sempre aparecer com os marcadores de exclusão, por exemplo em ERB: `<!--email_off--><%= user.email %><!--/email_off-->`.

### Scripts na VM

Rodam **na VM**, como `ubuntu` (sudo). Copiar com `scp` e executar por SSH. Não leem `.env`.

| Script | Quando |
| --- | --- |
| `script/vm-firewall.sh` | VM nova. iptables desta Ubuntu Oracle rejeita 80/443 depois do SSH; este script insere ACCEPT **antes** do REJECT e persiste. Não habilitar UFW. |
| `script/create-deploy-user.sh` | VM nova, **depois** do Docker (ou depois do primeiro `bin/kamal setup`, que instala Docker). Cria `deploy` no grupo `docker`, chave igual à de `ubuntu`, sem sudo. Kamal e o CD entram só como `deploy`. |

```bash
# na máquina do operador, com .env carregado
set -a && source .env && set +a
scp script/vm-firewall.sh script/create-deploy-user.sh ubuntu@"$KAMAL_HOST":
ssh ubuntu@"$KAMAL_HOST" 'bash ~/vm-firewall.sh && bash ~/create-deploy-user.sh'
```

Chave SSH da VM: `ssh-keygen -t ed25519 -C conectar-deploy`. Pública em `ubuntu` (cloud-init) e, se girar a chave, também em `/home/deploy/.ssh/authorized_keys`.

### Máquina do operador (depois da primeira)

Ruby (`.ruby-version`), Docker, `.env` / `config/master.key` / `.kamal/files/` (PEMs e senha staff) com os valores da environment `production`, chave SSH que o user `deploy` aceita. O CD no GitHub não precisa desta máquina se Variables e Secrets estiverem certos.
