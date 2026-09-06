# Bootstrap — do zero até poder desenvolver

Siga este arquivo só se estiver **recriando** o esqueleto. Nesta pasta o `rails new` **já rodou** (módulo `ProjetoApi`, 2026-09-06). Para o dia a dia: [README.md](../../README.md) na raiz. Ordem de produto: [roadmap.md](./roadmap.md).

Nome interno: **`projeto-api`**. Deploy na Oracle/Cloudflare é depois, na pasta `local/` (fora do git).

## 0. Estado atual deste ambiente (2026-09-05)

Máquina: WSL2 Ubuntu (`WESLEI`), workspace `/home/uexle/tcc`.

| Ferramenta | Situação |
| --- | --- |
| rbenv | instalado em `~/.rbenv` |
| Ruby 3.4.5 | instalado; **não estava no PATH** até `rbenv global 3.4.5` |
| Rails 8.1.2 | gem global presente |
| Bundler | 2.7.2 / 2.6.9 |
| gcc, make, build-essential | ok |
| libssl-dev, libyaml-dev, zlib1g-dev | ok |
| libsqlite3-0 | ok |
| libsqlite3-dev / sqlite3 CLI | **instalar** |
| Node no WSL | **ausente** (há npm do Windows em `/mnt/c/...` — não usar) |
| Docker Engine | 25.0.3 |
| Docker Compose | v2.24.6 |
| Git | 2.43.0 |
| GitHub CLI `gh` | **instalar** |
| Kamal | shim rbenv; usar o da app depois do `rails new` |

O `npm` do Windows no PATH do WSL é armadilha. Ignore-o.

## 1. Shell: rbenv sempre disponível

Garanta no `~/.bashrc` (e no `~/.profile` se usar login shell):

```bash
export PATH="$HOME/.rbenv/bin:$PATH"
eval "$(rbenv init - bash)"
```

Abra um terminal novo e confira:

```bash
rbenv global 3.4.5
ruby -v    # ruby 3.4.5
rails -v   # Rails 8.1.2
```

## 2. Pacotes do sistema (WSL)

```bash
sudo apt-get update
sudo apt-get install -y \
  sqlite3 libsqlite3-dev \
  libffi-dev \
  curl git unzip \
  gnupg ca-certificates
```

Chrome para system tests (quando chegar a hora; pode ser na primeira task de CI local):

```bash
# opcional agora; obrigatório quando rodar test:system
sudo apt-get install -y chromium-browser chromium-chromedriver || true
```

No Ubuntu recente o pacote pode ser `chromium` via snap; a task de ambiente pode ajustar. O workflow do GitHub usa o setup do próprio Rails.

## 3. GitHub CLI

```bash
sudo mkdir -p -m 755 /etc/apt/keyrings
curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg \
  | sudo tee /etc/apt/keyrings/githubcli-archive-keyring.gpg >/dev/null
sudo chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
  | sudo tee /etc/apt/sources.list.d/github-cli.list >/dev/null
sudo apt-get update
sudo apt-get install -y gh
gh auth login
```

## 4. Docker no WSL

Já existe. Confirme que o daemon responde **dentro do Linux**, não só no Docker Desktop do Windows:

```bash
docker ps
```

Se falhar, ative a integração WSL no Docker Desktop para esta distro e volte a testar.

## 5. Node: não é pré-requisito do Rails

A decisão atual (ADR 0007) usa daisyUI **sem** Node. Não instale nvm agora.

Se o plugin standalone falhar na hora de ligar o daisyUI, instale Node **no WSL** com nvm (nunca o Node do Windows) e registre isso num ADR.

## 6. Extensões do Cursor / VS Code (WSL)

Instale no lado Linux do editor:

- Ruby LSP (`Shopify.ruby-lsp`)
- Herb LSP (HTML+ERB)
- Tailwind CSS IntelliSense

Abra a pasta `/home/uexle/tcc` como workspace WSL, não como caminho `\\wsl$\...` misto com Windows.

## 7. Iniciar o repositório

Nesta pasta, que já contém `docs/`:

```bash
cd /home/uexle/tcc
git init
git add docs .gitignore
git commit -m "$(cat <<'EOF'
Add project specification and architecture decisions.

EOF
)"
```

Remoto **privado** quando for a hora:

```bash
gh repo create projeto-api --private --source=. --remote=origin
```

Imediatamente após o commit inicial de `docs/` ou após o `rails new`.

## 8. Criar a aplicação Rails **nesta** pasta

Módulo Ruby: `ProjetoApi`. Pasta do git continua esta.

```bash
cd /home/uexle/tcc
rbenv local 3.4.5

rails new . \
  --name=projeto-api \
  --database=sqlite3 \
  --css=tailwind \
  --javascript=importmap \
  --skip-git \
  --skip-jbuilder \
  --skip-action-mailbox \
  --skip-action-text \
  --skip-devcontainer
```

`--skip-git` porque o repositório já existe. Não pule Kamal, Solid, CI, Brakeman, RuboCop, Hotwire, testes, **Active Storage**.

O gerador vai criar `README.md`, `Gemfile`, `Dockerfile`, `.github/workflows/ci.yml`, `config/deploy.yml`, etc. **Não apague `docs/`.**

Se o gerador recusar diretório não vazio, acrescente `--skip-collision-check` (não use `--force` sem olhar o diff: ele não deve sobrescrever `docs/`).

## 9. Imediatamente após o `rails new`

```bash
bundle install
bin/rails db:prepare
bin/dev
```

Confira `http://localhost:3000` e `http://localhost:3000/up`.

Ainda **não** implemente modelos de produto. Commit do esqueleto Rails:

```bash
git add -A
git status   # revise; não commite secrets nem storage/*.sqlite3
git commit -m "$(cat <<'EOF'
Bootstrap Rails 8 application with Tailwind and Hotwire.

EOF
)"
```

## 10. O que ainda não fazer neste passo

- `generate authentication` — primeira fatia de produto, não o bootstrap
- `activerecord-tenanted` — task de tenancy, depois da CI
- daisyUI — pode ser a primeira task de UI, junto com layout mínimo
- Kamal deploy — precisa de VPS e secrets; direção em [cicd.md](./cicd.md); execução em `local/README.md`

## 11. Critério de “posso desenvolver”

- [ ] `ruby -v` e `rails -v` no WSL sem truques
- [ ] `docs/` versionado
- [ ] App Rails sobe com `bin/dev`
- [ ] `/up` responde
- [ ] Repositório GitHub existe (mesmo que só local no primeiro dia)
- [ ] Próximo trabalho é [first-tasks.md](./first-tasks.md), começando por CI/CD e `bin/setup`

O desenvolvimento de domínio (organização, projeto, schema) só começa depois da task 1 desse arquivo.
