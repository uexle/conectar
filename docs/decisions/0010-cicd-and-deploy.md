# 0010. CI/CD com GitHub Actions e Kamal

- Status: aceita
- Data: 2026-09-05

## Contexto

O processo certo precisa existir desde o primeiro PR: testes automáticos, análise estática, e um caminho de deploy reproduzível. Rails 8 já gera `.github/workflows/ci.yml` e `config/deploy.yml`. Kamal 2 é o deploy oficial para um VPS com Docker.

## Decisão

- **CI (todo PR e todo push):** GitHub Actions no workflow gerado, ajustado para SQLite (sem serviço Postgres). Passos: setup Ruby, `bin/setup` ou equivalente de teste, `bin/rails test`, RuboCop, Brakeman, bundler-audit. System tests entram quando o fluxo de login existir.
- **CD:** workflow separado. Até o VPS existir e `/up` responder 200 no apex, só `workflow_dispatch`. Depois: `push` em `main` com CI verde. Secrets no GitHub: chave SSH do VPS, `RAILS_MASTER_KEY`, senha do registry (GHCR), certificado/chave de origem Cloudflare.
- Imagem publicada em **GHCR** (`ghcr.io/<user>/<app>`).
- Repositório GitHub **privado** no início.
- Persistência: volume Docker montado em `/rails/storage` (plano de controle, SQLite por tenant, Solid, blobs Active Storage).
- TLS: Cloudflare no laranja (proxy) + **Origin Certificate** no kamal-proxy (`forward_headers: true`). SSL no painel: Full, depois Full (strict). Sem Let's Encrypt wildcard no proxy. Sem `host:` único no Kamal (portal + `admin` + slugs).
- Build da imagem: **`builder.arch: arm64`** (Oracle Ampere).
- Deploy de “app vazia” é válido: healthcheck em `/up`, página raiz mínima, sem dados de produto.

A implementação dos workflows e de `bin/setup` é a **primeira task de desenvolvimento**, depois do `git init` e do `rails new`. Este ADR só fixa a direção; o passo a passo está em [../engineering/cicd.md](../engineering/cicd.md).

## Consequências

- PRs não misturam “código sem teste” com “ainda não há CI”.
- Um VPS e um domínio são pré-requisitos do primeiro deploy, não do primeiro commit. IPs, OCIDs e o passo a passo Oracle/Cloudflare ficam na pasta `local/` do operador (fora do git).
- SQLite em produção exige backup do volume; isso entra na operação, não no bootstrap da app.
- Sem segundo host web: SQLite não compartilha disco entre VMs.

## Fontes

- [Kamal](https://kamal-deploy.org/)
- Workflow CI gerado pelo Rails 8
- [Deploying Rails + SQLite with Kamal](https://da.nmilne.com/deploying-rails-sqlite-with-kamal/)
