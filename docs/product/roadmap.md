# Roadmap

Plataforma utilizável de ponta a ponta antes de polimento. Comportamento: [behavior.md](./behavior.md). Arquitetura: [../architecture/overview.md](../architecture/overview.md). Cada checkpoint: testes e PR em `develop` ([infra.md](../guides/infra.md)). VPS: [setup.md](../guides/setup.md) — paralelo; não bloqueia `conectar.localhost`.

Ao fechar um checkpoint, mude **Estado** nesta tabela (`feito` / `pendente`). Não pule ordem.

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
| 8 | API gerada | pendente |
| 9 | RBAC além do owner | pendente |

**Próximo:** 8.

Pendências dos checkpoints fechados, fora da ordem (PR própria, quando couber):

- Do 4 ([#40](https://github.com/uexle/projeto-api/pull/40)): reset de senha no host do tenant (`/password` no `{slug}`).
- Do 5 ([#41](https://github.com/uexle/projeto-api/pull/41)): editar e arquivar/excluir projeto (nunca o último).
- Do admin: HTML `/settings` no `admin.*` (parametrizações do plano de controle; padrão Account). Settings de **um tenant** vistas pelo admin: depois. HTML `/settings` do produto (`{slug}`, JWT/Basic) fecha no CP8.

Ordem: núcleo (0–1) → base visual e home (2) → identidade no apex (3) → um SQLite de cliente (4) → um projeto + modelo + registro na UI (5–7) → o mesmo na API (8) → papéis além do owner (9).

Fora desta fila: OpenAPI se ainda for barato depois da 8. Cobrança, webhooks, SSO, API keys, host `dashboard.`.

## Entregáveis

**0 — Esqueleto.** App sobe, `/up` 200, spec em `docs/`.

**1 — Engenharia.** Workflows CI/CD e `config/deploy.yml` no git (volume `storage/`, apex + wildcard, arm64). VPS segue [setup.md](../guides/setup.md) em paralelo.

**2 — Dependências de UI + I18n + home.** [style.md](../reference/style.md): daisyUI no tema da paleta, Outfit, Phosphor (regular), tema do sistema (favicons já feitos). `en` + `pt-BR` via `t()`, locale por `Accept-Language`. Home do apex mínima na identidade (navbar + miolo). Layout é da superfície: cada casca nasce no checkpoint que a usa.

**3 — Portal.** `Platform::User` (nome, sobrenome, e-mail, senha) no apex. Cadastro **sem** slug/tenant. Login/logout/reset deste host. Cookie host-only. `/dashboard`, `/dashboard/organization` e `/dashboard/account`. Casca autenticada (portal e `admin.`). Seed `users`/`admins` (`Authorization`). Grupo padrão `users` no create; `admins` restrito. `admin.` só `admins`, UI pode ser placeholder. Sem link para o admin.

**4 — Tenant.** Gem tenanted. Do dashboard: um ambiente (nome + slug) → `requested` → job → `processing` → SQLite + seed (`owners`/`members`) + clone → `success` + link em nova aba. Cancelar só antes do job começar (`canceling` → `canceled`). Erro ou cancelado: nova tentativa após 1 h. Recusa segundo ambiente em voo e slug reservado. Login `Organizations::User` no `{slug}`, com a mesma casca autenticada. Org A não lê B.

**5 — Projeto.** Seed cria o primeiro projeto (identifier aleatório). Home do tenant continua home (`/`). Lista em `/projects` (sidebar abaixo de Home). Seletor de projeto na sidebar. Páginas de produto em `/{identifier}/…`. Owner já acessa; outro criador ganha `manage` naquele projeto. Teto 5 no plano livre.

**6 — Modelagem.** Rascunho + publicar só aditivo. Unique/required; N:1, 1:1 e N:N (modelo auxiliar com atributos extra); flag de dono; arquivo (Active Storage). Sem tabela/UI/API antes de publicar. Teto 30 modelos (auxiliares N:N não entram).

**7 — CRUD web.** Hotwire lista/new/edit/show/delete. Seletor N:1/1:1 visível; N:N: seleção múltipla e CRUD do auxiliar. Upload. Modelo com dono: `owners` vê tudo até a 9. Servidor autoriza o POST.

**8 — API.** Um controlador genérico no slug. JWT (1 h) e/ou Basic, flags no tenant. Permissão `api`. Envelope `{ data, meta }`. Sem cookie, sem `Platform::User`, sem API keys. HTML `/settings` no `{slug}` para ligar/desligar os esquemas (menu de parametrização do produto).

**9 — RBAC.** Grupos e papéis em `/groups` e `/roles` (permissões `groups` / `roles`); usuários em `/users` (permissão `users`); convite. Permissão `(projeto × recurso × ação × escopo)`. `own`/`all`. `members` mínimo. Mesmo `Checker` na UI e na API. No plano de controle, CRUD de grupos/papéis só em `admin.*`; o portal usa ownership no ambiente e não o recurso `organizations` (esse é o diretório staff).

> Parcial antecipado: UI tenant de grupos/papéis + editor de permissões (Formable), com catálogo e anti-escalada; CRUD Formable de usuários no admin (`platform_users`) e no tenant (`users`); CRUD de grupos/papéis no admin (`groups` / `roles`, catálogo fechado); edição de grupo busca membros/papéis no servidor (picker N:N); show do usuário lista os grupos que o ator pode ler. Ainda falta convite.
