# 0010. CI/CD com GitHub Actions e Kamal

- Status: aceita
- Data: 2026-09-05
- Atualizado: 2026-09-08 (`.env.example` + CD em `main`; sem pasta `local/` no git)

## Contexto

O processo certo precisa existir desde o primeiro PR: testes automáticos, análise estática, e um caminho de deploy reproduzível. Rails 8 já gera `.github/workflows/ci.yml` e `config/deploy.yml`. Kamal 2 é o deploy oficial para um VPS com Docker.

## Decisão

- **CI (todo PR e todo push em `develop`, `deploy` e `main`):** GitHub Actions no workflow gerado, ajustado para SQLite (sem serviço Postgres). Passos: setup Ruby, testes, RuboCop, Brakeman, bundler-audit. System tests entram quando o fluxo de login existir.
- **Git:** PRs de desenvolvimento em `develop`; `deploy` organiza o release; `main` é produção. Detalhe em [../engineering/git-workflow.md](../engineering/git-workflow.md).
- **CD:** workflow separado. Push em **`main`** e `workflow_dispatch`. `.env` no runner sai das Variables da environment `production`; Secrets: SSH, `RAILS_MASTER_KEY`, origin cert. `.env.example` é só o contrato dos nomes.
- Imagem no **registry local** do Kamal (`localhost:5555` na máquina que dispara o deploy; túnel SSH `127.0.0.1` ↔ VM). É o modo documentado do Kamal para **um** servidor e o default do `rails new`. Sem conta nem token de registry. GHCR/ECR entram se houver segundo host, time compartilhando digest, ou promoção de imagem entre ambientes.
- Repositório GitHub **privado** no início.
- Persistência: volume Docker montado em `/rails/storage` (plano de controle, SQLite por tenant, Solid, blobs Active Storage).
- TLS: Cloudflare no laranja (proxy) + **Origin Certificate** no kamal-proxy (`forward_headers: true`). SSL no painel: Full, depois Full (strict). Sem Let's Encrypt wildcard no proxy. `hosts` no Kamal = apex + `*.apex` (nunca um hostname só: portal + `admin` + slugs).
- Build da imagem: **`builder.arch: arm64`** (Oracle Ampere), de preferência `builder.remote` na própria VM.
- Deploy de “app vazia” é válido: healthcheck em `/up`, página raiz mínima, sem dados de produto.

Direção operacional: [../engineering/cicd.md](../engineering/cicd.md), [../infrastructure/vps.md](../infrastructure/vps.md), [`.env.example`](../../.env.example).

## Consequências

- PRs não misturam “código sem teste” com “ainda não há CI”.
- Um VPS e um domínio são pré-requisitos do primeiro deploy, não do primeiro commit. Procedimento: [../infrastructure/vps.md](../infrastructure/vps.md).
- SQLite em produção exige backup do volume; isso entra na operação, não no bootstrap da app.
- Sem segundo host web: SQLite não compartilha disco entre VMs. Registry local também não serve a dois hosts web — aí sim GHCR/Harbor.
- Fonte da imagem é o git (rebuild). Não há catálogo de tags no GitHub; o CD no Actions é o caminho repetível, não o laptop.

## Fontes

- [Kamal](https://kamal-deploy.org/)
- Workflow CI gerado pelo Rails 8
- [Deploying Rails + SQLite with Kamal](https://da.nmilne.com/deploying-rails-sqlite-with-kamal/)
