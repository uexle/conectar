# Infra

Git, CI, Kamal, persistência e contrato de produção. Primeira vez na máquina ou na VPS: [setup.md](./setup.md). Plataforma: [../architecture/overview.md](../architecture/overview.md). Comportamento: [../product/behavior.md](../product/behavior.md).

Um único serviço web (container Rails) atrás do kamal-proxy. Sem cluster, sem Postgres gerenciado, sem Redis no v1.

- **App:** Puma, Solid Queue in-process
- **Disco:** volume SQLite (plano de controle + um arquivo por tenant) e blobs Active Storage
- **DNS:** apex (portal) + wildcard `*.dominio` (tenants e `admin`)
- **TLS:** Cloudflare (proxy) + Origin Certificate no kamal-proxy; Full (strict) depois do cert na origem
- **Imagens:** registry local do Kamal (`localhost:5555` no operador; túnel até a VM)

Não no v1: vários hosts web, accessory Redis/Postgres, Kubernetes, LB Oracle, Let's Encrypt wildcard, GHCR. SQLite não compartilha disco entre VMs.

## Git

Desenvolvimento **sempre** entra em `develop` primeiro. No GitHub a branch padrão é `develop`.

| Branch | Papel |
| --- | --- |
| `develop` | Integração. Toda PR de trabalho aponta para cá. |
| `deploy` | Staging do release. Merge de `develop` quando for organizar o que vai a produção. |
| `main` | Produção. Só recebe merge de `deploy` **via PR**. Push em `main` dispara o deploy (quando o CD estiver ligado). |

**Proibido:** `git push` para `main` (direto ou `--force`). O GitHub rejeita. Merge só pela PR `deploy` → `main`. Não commitar direto em `main` nem em `deploy`.

Hook local: `.githooks/pre-push` — bloqueia push para `main` e corre o lint do job `checks` do CI: `bin/rubocop` e `bin/herb analyze`. Não corre `bin/rails test` nem `test:system` — isso é o CI (e o self-check antes de abrir a PR). `bin/setup` liga com `git config core.hooksPath .githooks`. Sem isso o hook não corre.

Merge em `develop`, `deploy` e `main` só com PR e com os jobs do CI verdes (`checks`, `test`, `system-test`). O GitHub recusa merge se algum falhar. Ruleset **Require green CI**, **sem** exigir a branch em dia: PR verde atrás de `develop` e sem conflito entra sem `update-branch` (cada atualização custava outro CI inteiro). O risco é duas PRs verdes que só quebram juntas; a rede é o CI da PR `develop` → `deploy`, que roda sobre o lote todo antes de produção.

Fluxo:

1. Branch a partir de `develop` (`feat/…`, `fix/…`, `chore/…`).
2. PR **para `develop`**. Título em inglês, verbo no início (`Add`, `Fix`, `Update`, `Remove`). Labels e assignee (autor) na criação (`gh pr create --label … --assignee @me`). Corpo no template.
3. CI verde → merge.
4. Fecho da demanda: apagar a **branch** (remota e local) e a **worktree** `.agents/worktrees/{n}` se existir. Nunca `develop`, `deploy` nem `main`. Não `gh pr merge --delete-branch` a partir de uma worktree.
5. Release: PR `develop` → `deploy`.
6. Produção: PR `deploy` → `main`.

Dependabot: `chore(deps):`; o título da PR pode ficar no formato do Dependabot. O bot já aplica `dependencies` e, se couber, `ruby` / `github_actions`.

### Labels

Toda PR precisa de pelo menos uma label de tipo **e** o autor como assignee **antes de existir no GitHub**. Não criar e “labelar ou atribuir depois”. Combinar quando o assunto for misto (`bug` + `documentation`).

| Assunto | Label |
| --- | --- |
| Feature / produto novo | `enhancement` |
| Correção | `bug` |
| Só documentação | `documentation` |
| Dependências | `dependencies` |
| GitHub Actions / workflows | `github_actions` |
| Gem / código Ruby (PRs de bump) | `ruby` |
| Acessibilidade | `accessibility` |

Não usar em PR de trabalho: `duplicate`, `invalid`, `wontfix`, `question`, `help wanted`, `good first issue` — são de triagem de issue.

`refactor`, `test` e `chore` (fora de deps) usam a label do efeito visível (`enhancement`, `bug`, `documentation` ou `github_actions`). PRs de release (`develop` → `deploy`, `deploy` → `main`) também levam label (`enhancement` se for o lote de produto; `bug` se o lote for só correção).

### Corpo da PR

Toda PR de trabalho usa o template [`.github/PULL_REQUEST_TEMPLATE.md`](../../.github/PULL_REQUEST_TEMPLATE.md). Preencher na criação. Sem corpo vazio e sem outro formato. Dependabot pode ficar com o corpo que o bot gera.

| Secção | Para avaliar | Como preencher |
| --- | --- | --- |
| **Why** | Se a mudança deve existir | 1–2 frases: problema ou decisão. Sem lista de arquivos. |
| **What** | Se o alcance cabe nesta PR | 2–4 bullets do efeito visível. Um assunto. |
| **Check** | Se já funciona, antes do merge | O que o autor **já** correu (teste, comando, fluxo). Frase no passado. Não é o que fazer depois do merge. Inclui `bin/rails test:system` se a PR tocar código (PR só `.md` não precisa; o pre-push não corre testes). Se a PR tiver tela: prints da jornada **neste PR** (corpo ou comentário). |
| **Notes** | Exceções | Risco, follow-up, o que ficou de fora. Apagar a secção se não houver. |

PR aberta a partir de uma issue: o corpo inclui **`Closes #n`** (keyword do GitHub: `Closes` / `Fixes` / `Resolves`). Sem isto a issue **não** fecha no merge. Só mencionar `#n` não chega. PRs sem issue de origem omitem a linha.

Título em inglês. Corpo em português, curto. PRs de release usam o mesmo molde, mais curto (Why = o lote; Check = o que já passou: CI nesta PR, `/up` se o lote for para `main` e isso já tiver sido conferido no `deploy`).

### Commits

[Conventional Commits](https://www.conventionalcommits.org/), inglês, imperativo, sem ponto final.

Tipos: `feat`, `fix`, `chore`, `docs`, `ci`, `test`, `refactor`, `style`. Escopo opcional: `fix(ci): restore schema.rb for test prepare`.

Um assunto por commit e por PR.

## CI e CD

### CI

`.github/workflows/ci.yml` — só em PR (sem CI no push em `develop`). Em `main` o CD chama o mesmo workflow (`workflow_call`). Concurrency por PR cancela o run anterior da mesma PR; o `workflow_call` do CD fica noutro grupo para não ser cancelado. `runs-on: ubuntu-latest` (GitHub-hosted; sem runner self-hosted neste repositório). SQLite no runner. Três jobs, porque o GitHub cobra cada job por minuto cheio:

- `checks` — tudo o que leva segundos: RuboCop + `bin/herb analyze` (parse/compile de HTML+ERB, sem formatter e sem Node), Brakeman, bundler-audit, importmap audit. Também decide o que a PR precisa.
- `test` e `system-test` — depois de `checks` passar, correm `bin/rails test` e `test:system` via `bin/retry-tests` (até 3 execuções por teste que falha, ver [testing.md](../reference/testing.md)).

PR que só toca `.md`, `docs/`, `postman/`, imagens raster de `public/brand/` (PNG, JPEG, GIF, WebP; os SVG da interface contam como código), `.agents/references/`, modelos do GitHub ou `dependabot.yml` pula `test`, `system-test`, Brakeman e importmap audit. `docs/reference/style.md` e `.agents/skills/` contam como código porque os testes os leem. Em PRs, o bundler-audit corre quando o diff toca `Gemfile`, `Gemfile.lock` ou `config/bundler-audit.yml`. Push, `workflow_call` ou erro na detecção habilitam todas as checagens. Se `checks` falhar, as suítes ficam `skipped` e o ruleset bloqueia o merge pelo `checks` vermelho.

`.github/workflows/audit.yml` — bundler-audit diário em `develop` (e `workflow_dispatch`); `main` já passa pelo bundler-audit no CD antes de cada deploy. Run vermelho = abrir uma PR que atualiza a gem. O agendamento só começa quando o arquivo chega a `main` (o GitHub agenda pela branch padrão).

Teste que falhou: `gh run rerun {id} --failed` (só os jobs vermelhos). “Re-run all jobs” repete `checks` e o job que passou.

Dependabot agrupa minor e patch de gems numa PR por semana, e as actions noutra; major vem em PR própria.

### CD

`.github/workflows/deploy.yml` — `workflow_dispatch` e push em `main`, **só se `github.ref` for `main`**. Environment `production` (`url` = `https://$APP_HOST`). Job `ci` (`uses` o workflow CI) e job `deploy` com `needs: ci`. Timeout 30 min. `concurrency` não cancela um deploy no meio (`db:prepare`).

O job **monta** `.env` a partir das Variables e dos Secrets da environment (não copia `.env.example`), grava os arquivos dos Secrets, confia a host key da VPS, `bin/kamal deploy`, `curl` em `/up`. Docker no runner (ubuntu-latest). Build arm64 remoto na VPS.

Host key no CD: `ssh-keyscan` **sem** `-H` (entradas com o IP em claro) e tipos `rsa,ecdsa,ed25519`. O Kamal valida via SSHKit/Net::SSH; known_hosts **hashed** (`-H`) faz o SSHKit devolver só o primeiro tipo e estourar `Net::SSH::HostKeyMismatch` quando o servidor oferece outro ([kamal#1814](https://github.com/basecamp/kamal/issues/1814)). Não fazer `>>` em cima de lixo — reescrever `~/.ssh/known_hosts` e falhar se o scan vier vazio.

Push em `main` **não** cria GitHub Release. Sobe o container com o SHA do git. Release (tag, notas, `gh release`) é outro passo, se um dia existir.

`.env.example` lista os nomes. `.pem.example` mostra o formato PEM. Nenhum dos dois é valor de produção.

Na máquina do operador, criar os gitignored com os **mesmos valores** da environment (cofre / GitHub), não com o conteúdo do example.

| Arquivo | Valor vem de |
| --- | --- |
| `.env` | Variables (`APP_HOST`, `KAMAL_SSH_USER`, `WEB_CONCURRENCY`) e Secrets (`KAMAL_HOST`, `CONECTAR_STAFF_EMAIL`) |
| `config/master.key` | Secret `RAILS_MASTER_KEY` |
| `.kamal/files/origin.pem` | Secret `CERTIFICATE_PEM` |
| `.kamal/files/origin-key.pem` | Secret `PRIVATE_KEY_PEM` |
| `.kamal/files/conectar_staff_password` | Secret `CONECTAR_STAFF_PASSWORD` |

`.kamal/secrets` só faz `$(cat …)` nesses caminhos. Staging do Kamal (PEMs, senha staff) fica em `.kamal/files/`; `master.key` permanece em `config/` (convenção Rails).

### Environment `production`

**Variables** (texto claro se o repo for público; `APP_HOST` já é o hostname):

| Variable | Uso |
| --- | --- |
| `APP_HOST` | apex |
| `KAMAL_SSH_USER` | opcional, default `deploy` |
| `WEB_CONCURRENCY` | opcional, default `2` |

**Secrets:**

| Secret | Arquivo no runner / na máquina do operador |
| --- | --- |
| `KAMAL_HOST` | IPv4 da VPS (o CD grava no `.env`; não entra no contentor Rails) |
| `CONECTAR_STAFF_EMAIL` | e-mail do staff padrão no contentor (`Platform::StaffCredentials`; default `ops@example.com`) |
| `RAILS_MASTER_KEY` | `config/master.key` |
| `SSH_PRIVATE_KEY` | chave do user `deploy` (só no agent) |
| `CERTIFICATE_PEM` | `.kamal/files/origin.pem` |
| `PRIVATE_KEY_PEM` | `.kamal/files/origin-key.pem` |
| `CONECTAR_STAFF_PASSWORD` | `.kamal/files/conectar_staff_password` (obrigatório no CD) |

IP novo: atualizar o Secret `KAMAL_HOST` (e o `.env` local). Sem PR só por causa do IP.

O job de CD só corre se `github.ref` for `main` (`workflow_dispatch` noutra branch é ignorado). A environment `production` restringe deploys a `main`. Required reviewers / wait timer são regra de plano pago em repo privado e **não** se usam: quem dispara o job não pode aprovar o próprio pending deploy, e o GitHub **não** deixa o autor aprovar a própria PR. A trava útil é PR + CI verde, não self-review.

Fonte da imagem é o git (rebuild). Não há catálogo de tags no GitHub; o CD no Actions é o caminho repetível, não o laptop. Registry local também não serve a dois hosts web — aí sim GHCR/Harbor.

## Kamal (`config/deploy.yml`)

Valores: environment `production` no GitHub (Variables + Secrets). Contrato dos nomes: [`.env.example`](../../.env.example).

- Um host web. SSH `KAMAL_SSH_USER` (grupo `docker`, sem sudo). `ubuntu` só no bootstrap.
- Registry **local** `localhost:5555` (loopback na máquina que dispara o deploy + túnel SSH). Sem GHCR no v1: o Kamal 2.12 faz `docker login -p` e o Docker 29 recusa.
- Volume `projeto_api_storage:/rails/storage`. Sem isso cada deploy apaga dados.
- `builder.arch: arm64` e `builder.remote` na própria VM (o runner do Actions é amd64).
- Proxy: origin cert, `forward_headers: true`, `hosts` = apex + `*.apex`. Sem Let's Encrypt. Sem um hostname só.
- Env claro (`APP_HOST`, `SOLID_QUEUE_IN_PUMA`, `WEB_CONCURRENCY`, `CONECTAR_STAFF_EMAIL`) e secrets `RAILS_MASTER_KEY` + `CONECTAR_STAFF_PASSWORD` vêm de `.env` + `.kamal/secrets`.

### Três lugares, três papéis

Não misturar. Cada um responde uma pergunta.

| Lugar | Pergunta | Onde se define | Entra no container? |
| --- | --- | --- | --- |
| `.env` | Para onde o deploy aponta? | [`.env.example`](../../.env.example) lista os nomes. Valores: environment `production` (Variables `APP_HOST`, `KAMAL_SSH_USER`, `WEB_CONCURRENCY`; Secrets `KAMAL_HOST`, `CONECTAR_STAFF_EMAIL`). O CD grava o `.env`. Na máquina do operador, o mesmo arquivo à mão. | Só o que `deploy.yml` copia em `env.clear` (`APP_HOST`, `WEB_CONCURRENCY`, `CONECTAR_STAFF_EMAIL`). `KAMAL_HOST` fica na máquina que dispara o Kamal. |
| Secrets do Kamal | Como o deploy entra na VM e abre o Rails? | GitHub Secrets da environment `production`. `.kamal/secrets` só faz `$(cat arquivo)` — não guarda valor. | `RAILS_MASTER_KEY` e `CONECTAR_STAFF_PASSWORD` sim (`env.secret`). Certificado e chave TLS ficam no proxy. `SSH_PRIVATE_KEY` não: só o Actions usa para SSH, e não está em `.kamal/secrets`. |
| Credentials | O que a aplicação lê depois de subir? | `config/credentials.yml.enc` no git. Editar com a master key de produção: `bin/rails credentials:edit` (sem `--environment`, que cria outra chave e o container não a recebe). | Não como arquivo solto. O Rails abre com a master key que o Kamal injetou. |

Cadeia da master key: Secret `RAILS_MASTER_KEY` → `config/master.key` na máquina do deploy → `.kamal/secrets` → variável no container → Rails decifra `credentials.yml.enc`.

SMTP é credentials (`smtp.address`, `smtp.user_name`, `smtp.password`, `smtp.from`), não `.env` e não Secret do GitHub. Sem `address` **e** `from`, `ApplicationMailer.configured?` é `false`: o deploy sobe, o e-mail não sai (a falha não é engolida) e as opções que dependem dele ficam indisponíveis (cadastro público e login por código: as telas `/signup` e `/login/code/new` dizem “indisponível no momento” e `/login` mantém os links; reautenticação por código e verificação de e-mail somem); a senha segue valendo. Em desenvolvimento o e-mail vai para arquivos em `tmp/mails`. Código novo que dependa de e-mail consulta `ApplicationMailer.configured?`.

Staff padrão: Secrets `CONECTAR_STAFF_EMAIL` + `CONECTAR_STAFF_PASSWORD`. No boot (`bin/docker-entrypoint`), após `db:prepare`: se o grafo platform ainda não existe, `Platform::Seed` cria grupos/papéis/user; senão `Platform::StaffCredentials.sync!` aplica a senha do Secret ao user desse e-mail (só escreve se o digest não bater). Alterar o Secret e redeployar atualiza o login staff. Seed é bootstrap do ambiente vazio — mudanças estruturais em apps já rodando vão em migrations, não no seed.

Para redefinir do zero, o formato é este. Nenhum valor real entra no git.

`.env` (nomes em [`.env.example`](../../.env.example)):

```
KAMAL_HOST=1.2.3.4
APP_HOST=example.com
KAMAL_SSH_USER=deploy
WEB_CONCURRENCY=2
CONECTAR_STAFF_EMAIL=ops@example.com
```

`APP_HOST` é o apex, sem `https://` e sem porta. `KAMAL_HOST` é o IPv4 da VPS.

Secrets (o valor no GitHub é o conteúdo do arquivo; `.kamal/secrets` continua só com `$(cat …)`):

| Secret | Formato |
| --- | --- |
| `RAILS_MASTER_KEY` | uma linha hexadecimal, o conteúdo de `config/master.key` |
| `SSH_PRIVATE_KEY` | `-----BEGIN OPENSSH PRIVATE KEY-----` … `-----END OPENSSH PRIVATE KEY-----` (ed25519) |
| `CERTIFICATE_PEM` | o bloco de [origin.pem.example](../../.kamal/files/origin.pem.example) |
| `PRIVATE_KEY_PEM` | o bloco de [origin-key.pem.example](../../.kamal/files/origin-key.pem.example) |
| `CONECTAR_STAFF_PASSWORD` | uma linha, a senha do staff padrão (obrigatório no CD; na máquina do operador: `.kamal/files/conectar_staff_password`) |

Credentials (`bin/rails credentials:edit`, arquivo padrão `config/credentials.yml.enc`, cifrado com `config/master.key`; sem `--environment`, que cria outra chave e o container não a recebe):

```yaml
smtp:
  address: smtp.example.com
  user_name: usuario
  password: senha
  from: "conectar <no-reply@example.com>"
google:
  client_id: 123-abc.apps.googleusercontent.com
  client_secret: segredo
```

`address` é hostname, sem esquema. `from` é o remetente (nome e endereço). Porta 587 e autenticação `plain` já estão no código. O domínio do remetente precisa de SPF, DKIM e DMARC; sem isso reset e códigos caem em spam.

`google` é opcional (também `GOOGLE_CLIENT_ID` / `GOOGLE_CLIENT_SECRET`); sem as duas chaves o Google some ([ADR 0003](../architecture/decisions/0003-google-no-portal.md)). Passo humano por ambiente: criar um OAuth client (tipo web) no Google Cloud com a URI de redirecionamento `https://<apex>/auth/google_oauth2/callback` (em desenvolvimento, `http://conectar.localhost:3000/auth/google_oauth2/callback`).

**Produção validada (2026-11-14, onda 5, fatia D).** SMTP pela OCI Email Delivery (região São Paulo), porta 587 com STARTTLS `:auto`; domínio do remetente com SPF único, DKIM ativo e DMARC `p=none` no DNS (Cloudflare). O Google usa um único OAuth client web com uma única URI de callback, `https://<apex>/auth/google_oauth2/callback`, que serve as três finalidades (`sign_in`, `connect`, `sign_up`): não se registra callback por tenant nem por finalidade. O login com Google no tenant foi validado pelo dono em produção depois da correção da #479 (PR #480, deploy `bece0e0a`); o login não cadastra, o cadastro pelo Google é `/signup/google`. O modo da tela de consentimento (Teste ou publicada) não consta nos docs nem no log e segue sem resposta do dono: este guia não o afirma.

Roteiro de verificação em produção (o dono executa o que exige caixa de e-mail e conta Google reais; o agente só lê logs e sonda sem autenticação): `/up` → 200; portal (cadastro, `/login/code`, reset em `/password`, passagem do dashboard); tenant com Google ligado (`/login`, conexão e desconexão em Conta, `/signup` por e-mail e pelo Google, auditoria `account.signed_up`); `/settings` → Autenticação; com cadastro desligado, `GET /signup` e `POST /signup/google` → 404; `/emails` (admin) com o envio como `sent`.

Varredura de logs, sem valores: `bin/kamal app logs` e `bin/kamal proxy logs` salvos em arquivo, depois `grep -cE` por `token=`, `state=`, `code=`, `verifier`, `challenge`, `eyJ`, `Authorization`, `senha|password` e e-mail em linha de request; só as contagens vão para o log da issue, nunca as linhas. **Risco conhecido, não resolvido:** a varredura pós-deploy de 2026-11-14 (6 h, `bece0e0a`) achou valores reais de token, `state`, `code`, `start_token`, `challenge` e token de reset em logs da app e do kamal-proxy. O proxy registra a query de cada request no campo `query`, que o filtro do Rails não alcança. O item de logs do aceite, portanto, não passou limpo. O dono aceitou o risco em 2026-11-14 até haver observabilidade ([#486](https://github.com/uexle/projeto-api/issues/486)): reabrir antes de enviar logs para fora da VPS ou dar acesso a ela a outra pessoa. Não copie linhas de log para issue, PR ou chat. A retenção é a rotação de ~10 MB de [Logs](#logs).

Sem `CONECTAR_STAFF_PASSWORD` no container, o seed na primeira criação gera uma senha aleatória e não a guarda; boots seguintes não alteram a senha.

A máquina que dispara o Kamal (operador ou runner) precisa de Docker. O primeiro `bin/kamal setup` é nessa máquina (instala Docker na VM). Depois: `bin/kamal deploy` ou o CD.

Garantir `GET /up` → 200. Deploy de “app vazia” é válido: healthcheck em `/up`, página raiz mínima.

### Logs

A app escreve em STDOUT (`docker logs` / `bin/kamal app logs`). Cada linha de request leva `request_id`, `surface` (`portal`/`admin`/`tenant`/`api`) e `tenant`; depois de autenticado, `actor=<tipo>:<id>` (só id — nunca e-mail). Linhas de job levam `tenant` e `request_id` de quem enfileirou. As falhas relatadas com `Rails.error.report` saem em uma linha `[error] class=… handled=… message=…` (e-mail mascarado, segredos filtrados). Log de aplicação serve a operação; o histórico de ações de usuários é a auditoria.

Retenção: `config/deploy.yml` não declara `logging:`, então o Kamal 2.12 aplica o padrão `--log-opt max-size=10m` (sem `max-file`): o Docker guarda um único arquivo de ~10 MB por contêiner, e o histórico mais antigo se perde na rotação. Se isso não bastar, a saída é `logging.options` (`max-size`, `max-file`) ou enviar os logs para fora do host — decisão de infra, não de código.

### Ambientes de referência do TCC

Em produção, a migração agenda a semente para rodar após o boot. Ela cria a Empresa A com o projeto Suporte, os modelos, registros e anexos de chamados, e a Empresa B com um projeto inicial vazio. O endereço de `CONECTAR_STAFF_EMAIL` recebe uma conta verificada no grupo de donos de cada ambiente, sem senha inicial. O job usa o endereço da plataforma em tempo de execução e ignora o valor padrão `ops@example.com`.

Para reexecutar no contêiner após o boot, rode `bin/rails runner 'Platform::ReferenceDemoSeedJob.perform_later'`. A execução retoma o que falta e preserva registros existentes. Use o mesmo comando para inicializar a semente em uma instalação criada diretamente pelo schema.

## Persistência

| Papel | Tecnologia | Tenanted |
| --- | --- | --- |
| Plano de controle | SQLite (schema próprio: Platform::User, orgs, billing futuro) | não |
| Dados de cada organização | SQLite (schema próprio: Organizations::User, projetos, catálogo, registros) | sim |
| Solid Queue / Cache / Cable | SQLite | não (app) |

WAL e o tuning de produção que o Rails 8 gera devem permanecer. Active Storage em disco, no mesmo volume que os SQLite. O banco só guarda a referência.

`storage/` fora da imagem Docker. Sem isso, cada deploy apaga tenants, o plano de controle e os blobs.

Backup: snapshot do volume e, por tenant, uma cópia semanal do SQLite (`Organizations::SnapshotJob` em `config/recurring.yml`, `VACUUM INTO`) em `storage/backups/tenants/{slug}/`, mesmo volume, as 4 mais recentes. Blobs ficam só no volume. Restaurar um tenant: `bin/rails tenants:restore SLUG=acme SNAPSHOT=storage/backups/tenants/acme/<timestamp>` (dentro do container); cópia de antes de uma migração pede `db:migrate` depois. Unidade lógica de restore de cliente = arquivo SQLite do tenant + blobs daquele tenant. Restore de tenant não reescreve `Platform::User` nem o registry. Restore do plano de controle não reescreve `Organizations::User` nem senhas do produto.

Um arquivo por organização escala em número de clientes e em carga moderada por cliente. Não é analytics pesado nem vários hosts web compartilhando o mesmo SQLite.
