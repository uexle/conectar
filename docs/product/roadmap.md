# Roadmap

Plataforma utilizável de ponta a ponta antes de polimento. Comportamento: [behavior.md](./behavior.md). Arquitetura: [../architecture/overview.md](../architecture/overview.md). Cada checkpoint: testes e PR em `develop` ([infra.md](../guides/infra.md)). VPS: [setup.md](../guides/setup.md) — paralelo; não bloqueia `conectar.localhost`.

Ao fechar um checkpoint, mude **Estado** nesta tabela (`feito` / `parcial` / `pendente`). `parcial` = o entregável do núcleo está no código, falta um item nomeado em **Falta**. Não pule ordem.

## Estado

| # | Checkpoint | Estado |
| --- | --- | --- |
| 0 | Esqueleto Rails + git | feito |
| 1 | CI + Kamal no repositório | feito |
| 2 | Dependências de UI + I18n + home | feito |
| 3 | Portal (conta + dashboard) | feito |
| 4 | Organização + tenant | feito |
| 5 | Projeto | feito |
| 6 | Modelagem | feito |
| 7 | CRUD web | feito |
| 8 | API gerada | feito |
| 9 | RBAC além do owner | parcial |

**Próximo:** 10 (fecha o 9).

### Fila restante (v1)

Mesmo padrão. Só o que [behavior.md](./behavior.md) já pede ou a casca já exige; sem inventar stack. PR própria, quando couber.

| # | Checkpoint | Estado |
| --- | --- | --- |
| 10 | Convite de usuário no tenant | pendente |
| 11 | Settings do admin (`admin.*`) | pendente |
| 12 | Arquivar projeto (nunca o último) | pendente |
| 13 | Casca: heading, forbidden, overlay, erros | pendente |
| 14 | SMTP em produção (reset, códigos e convite) | parcial |

O 10 é o que falta para fechar o 9. Os 11–14 são leftovers de 1–5 e da casca, não antecipam cobrança nem SSO.

Ordem do núcleo: 0–1 → 2 → 3 → 4 → 5–7 → 8 → 9. Depois a fila restante, sem pular o convite para polimento da landing.

Fora desta fila (já recusado ou gancho em behavior.md): OpenAPI se ainda for barato. API keys (terceiro esquema em `/settings`). Settings de **um tenant** vistas pelo admin. Cobrança, webhooks, SSO, host `dashboard.`, denylist de JWT, TOTP/MFA. Homes placeholder do dashboard/admin e rota dedicada `/pricing` (a secção `/#pricing` na landing já existe). Dois planos gratuitos (`test` / `standard`) no dashboard; pedido e staff **depois**; pago continua fora.

### Programas fora da fila numerada

**Auditoria (#145) e evolução de modelos publicados (#158).** Entregues no código: trilha de auditoria append-only por persistência (plano de controle e tenant), eventos de autenticação e retenção ([ADR 0005](../architecture/decisions/0005-trilha-de-auditoria.md)); publicação por operações, chaves de unicidade compostas, afrouxar e apertar obrigatório/único, valor padrão e enumeração que só cresce ([ADR 0006](../architecture/decisions/0006-publicacao-por-operacoes.md); mapa em [modelagem.md](../architecture/diagrams/modelagem.md)). Falta a decisão do dono sobre o backlog da âncora #158 (arquivar/remover atributo, converter tipo…).

**Autenticação e e-mail (#137, #165, #168).** Entregue no código: e-mail verificado e imutável, conta sem senha, cadastro e login por código, reautenticação, Google no portal, sessões activas, registro de e-mails, organização em `Authentication::`. Trilha de decisões: [ADRs 0001–0004](../architecture/decisions/). Falta: o passo humano do 14 (SMTP) e criar o OAuth client do Google com credentials em produção. A auditoria de ações sensíveis (#145) é programa à parte: o núcleo, o plano de controle e o tenant existem ([ADR 0005](../architecture/decisions/0005-trilha-de-auditoria.md)); os eventos de autenticação e a retenção seguem nas suas fatias.

## Entregáveis

**0 — Esqueleto.** App sobe, `/up` 200, spec em `docs/`.

**1 — Engenharia.** Workflows CI/CD e `config/deploy.yml` no git (volume `storage/`, apex + wildcard, arm64). VPS segue [setup.md](../guides/setup.md) em paralelo.

**2 — Dependências de UI + I18n + home.** [style.md](../reference/style.md): daisyUI no tema da paleta, Outfit, Phosphor (regular), tema do sistema (favicons já feitos). `en` + `pt-BR` via `t()`, locale por `Accept-Language`. Home do apex mínima na identidade (navbar + miolo). Layout é da superfície: cada casca nasce no checkpoint que a usa.

**3 — Portal.** `Platform::User` (nome, sobrenome, e-mail, senha opcional; e-mail provado por código) no apex. Cadastro **sem** slug/tenant. Login/logout/reset deste host. Cookie host-only. `/dashboard`, `/dashboard/organization` e `/dashboard/account`. Casca autenticada (portal e `admin.`). Seed `users`/`admins` (`Authorization`). Grupo padrão `users` no create; `admins` restrito. `admin.` só `admins`, UI pode ser placeholder. Sem link para o admin.

**4 — Tenant.** Gem tenanted. Do dashboard: um ambiente (nome + slug) → `requested` → job → `processing` → SQLite + seed (`owners`/`members`) + clone → `success` + link em nova aba. Cancelar só antes do job começar (`canceling` → `canceled`). Erro ou cancelado: nova tentativa após 1 h. Recusa segundo ambiente em voo e slug reservado. Login `Organizations::User` no `{slug}`, com a mesma casca autenticada. Org A não lê B. Reset de senha neste host (`/password`) **já existe**; o envio do e-mail em produção é o 14.

**5 — Projeto.** Seed cria o primeiro projeto (identifier aleatório). Home do tenant continua home (`/`). Lista em `/projects` (sidebar abaixo de Home). Seletor de projeto na sidebar. Páginas de produto em `/{identifier}/…`. Owner já acessa; outro criador ganha `manage` naquele projeto. Teto 5 no plano teste. Editar e excluir (nunca o último) **já existem**. Arquivar como estado (não só apagar) é o 12.

**6 — Modelagem.** Rascunho + publicar só aditivo. Unique/required; N:1, 1:1 e N:N (modelo auxiliar com atributos extra); flag de dono; arquivo (Active Storage). Sem tabela/UI/API antes de publicar. Teto 30 modelos no plano teste (auxiliares N:N não entram).

**7 — CRUD web.** Hotwire lista/new/edit/show/delete. Seletor N:1/1:1 visível; N:N: seleção múltipla e CRUD do auxiliar. Upload. Modelo com dono: `owners` vê tudo até a 9. Servidor autoriza o POST.

**8 — API.** Feito: controlador genérico no slug (`/api/projects/{project}/{model}`); JWT (1 h) e/ou Basic; flags no tenant (`/api/access` + HTML `/settings`); permissão `api`; envelope `{ data, meta }`; paginação; rate limit; download de arquivo reautorizado. Sem cookie, sem `Platform::User`. Falta (fora da fila, não bloqueia o 9): OpenAPI se barato; API keys (gancho). JWT sem denylist é contrato do v1 (TTL 1 h; troca de senha não mata o Bearer até `exp`).

**9 — RBAC.** Feito: grupos e papéis em `/groups` e `/roles`; usuários em `/users` (senha na criação); permissão `(projeto × recurso × ação × escopo)`; `own`/`all`; `members` mínimo; anti-escalada (`covered_by?`); mesmo `Checker` na UI e na API; picker N:N na edição do grupo; show do usuário lista os grupos visíveis; no admin, CRUD de usuários/grupos/papéis (`platform_users` / `groups` / `roles`, catálogo fechado). O portal usa ownership no ambiente, não o recurso `organizations`. Falta: **convite** (e-mail; o colega define a senha) — é o 10. Sem isso o owner cria a conta do colega (com senha, ou sem senha para ele entrar por código).

**10 — Convite.** Quem tem `users` convida por e-mail no `{slug}`; o colega define a senha; **não** ganha `Platform::User`. Token de convite ≠ reset. Sem SSO (fora do v1).

**11 — Settings do admin.** HTML `/settings` no `admin.*` (plano de controle: flags, tetos, grupo padrão do portal — o TODO em `Platform::Group`). Padrão Account: um card por secção. Não é a ficha de uma org e não abre o SQLite do tenant.

**12 — Arquivar projeto.** Estado de arquivo além do destroy; nunca o último. Quem tiver `projects`.

**13 — Casca.** Heading visível nas telas de auth (`h1`); forbidden autenticado com saída; overlay da sidebar com `aria-expanded` e foco; erros Formable com `role="alert"`; cadastro nome/sobrenome empilha abaixo de `sm`. Alinha [WCAG 2.2 AA](https://www.w3.org/TR/WCAG22/) (teclado, heading, alvo) à casca que `style.md` já descreve — sem novo token de marca.

**14 — SMTP.** Código pronto: remetente e credentials de correio, falha de envio visível, registro de e-mails ([ADR 0004](../architecture/decisions/0004-registro-de-emails-enviados.md)). Falta (passo humano): cadastrar `smtp` nas credentials de produção ([infra.md](../guides/infra.md)) e confirmar um reset real. Sem isso o cadastro público e as opções por código ficam ocultos no VPS e o reset não envia.
