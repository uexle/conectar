# Produto — comportamento e contratos

Requisitos de comportamento, URLs, isolamento, API, schema, jobs e testes exigidos. Arquitetura: [../architecture/overview.md](../architecture/overview.md), [hosts-and-modules.md](../architecture/hosts-and-modules.md). Roadmap: [roadmap.md](./roadmap.md). Como documentar: [../guides/documentation.md](../guides/documentation.md).

## Mapa de leitura

| Tarefa | Secções |
| --- | --- |
| Portal / landing / dashboard | § Comportamento → Portal; § URLs |
| Tenant UI / RBAC / settings | § Comportamento → Tenant; § Isolamento |
| Admin / staff | § Comportamento → Admin |
| API JSON / tokens / envelope | § API (e contratos de status) |
| Schema / publicação / jobs | § Schema e jobs |
| O que testar (negativos, banca) | § Testes (+ [testing.md](../reference/testing.md) para *como*) |

## Comportamento

Atores: visitante, Platform::User (portal), staff (`admin.app.com`), Organizations::User (produto; em especial o grupo `owners`). Locale das telas: `pt-BR` e `en`. Identifiers e rotas em inglês.

### Portal (`app.com`)

- Landing / home. Navbar: Como funciona (`/#how-it-works`), Planos (`/#pricing`), Documentação (`/#documentation` — secção na home; página dedicada **depois**), Download (placeholder desabilitado; PWA/instalador **depois**). How-it-works: runway com pin+scrub (GSAP ScrollTrigger) — demo e copy do beat activo no mesmo stage (conta→ambiente→publicar→API); click seek alinha o scroll; `prefers-reduced-motion` cai em passos clicáveis sem pin. Chrome contínuo da demo (sem painéis formulário vazios). Planos: visitante — Teste com CTA Criar conta; autenticado — Teste com CTA Planos (`/dashboard/plan`); Padrão com CTA desabilitado “Available soon” / “Disponível em breve” (upgrade real fica **depois**; o dashboard ainda mostra Solicitar desabilitado). Hero: Ver como funciona (`/#how-it-works`, visitante ou autenticado); visitante — Criar conta na navbar desde `sm`, Entrar também desde `sm` excepto em `md`–`lg` (só Criar conta, por espaço com Download); autenticado — Dashboard na navbar. v1: home + cadastro/login + dashboard.
- Cadastro público (v1 grátis): nome, sobrenome, e-mail e senha **opcional**. **Nada é criado antes do código** enviado por e-mail: o pedido valida os dados (e-mail repetido recusa como antes), guarda nome/e-mail e, se houver senha, **só o digest bcrypt** no `payload` de um código `sign_up` (nunca a senha), envia o código e abre a tela "digite o código" (`/signup/code`). Só ao acertar cria o `Platform::User` (verificado, grupo padrão `users`, papel `member` sem permissões de catálogo staff, com ou sem senha) e inicia a Session. Sem `ApplicationMailer.configured?` o cadastro fica indisponível (a tela explica; `POST` responde 404) e o login por senha segue.
- Métodos de login: **portal** senha, código por e-mail ou Google; **tenant** senha ou código; **staff (`admin.*`)** só e-mail e senha (rotas do código respondem 404 e não há botão). Detalhes do código na secção abaixo.
- **E-mail imutável** (portal, tenant e staff): o e-mail só se grava na criação da conta. Account o mostra em texto (só leitura); `/users` (tenant e admin) o mostra só leitura na edição; a API recusa valor diferente do actual com `422` (`fields.email`), e aceita o igual (no-op). Consequência assumida: caixa perdida ou e-mail digitado errado = conta inacessível; não há troca nem recuperação de e-mail neste programa. O e-mail do staff vem do env (`CONNECTAR_STAFF_EMAIL`) e não é editável.
- Login/logout e reset de senha **só deste host**.
- Dashboard autenticado (`PortalController`): conta, planos (dois SKUs gratuitos; o teste é o default), criar ou acompanhar **o** ambiente por **ownership** (`created_by`) — não pelo recurso `organizations` do catálogo. Usuário **sem senha** só cria o ambiente se o login por código estiver disponível (o owner do tenant nasce sem senha e entra por código); senão a tela recusa e pede para definir uma senha (a ação de definir chega com a reautenticação). Sem UI de grupos/papéis na account — isso fica no admin. Trocar para o plano padrão pelo produto fica **depois** (o botão de solicitar existe, desabilitado).
- Staff **não** se cadastra aqui. Platform::User comum **não** entra em `admin.app.com`. Sem botão para o admin.

### Tenant (`{slug}.app.com`)

- Login/logout e reset de senha **deste host**, contra Organizations::User. O login também aceita o código por e-mail (`/login/code`, mesmo desenho do portal; o cookie de vínculo é host-only deste `{slug}`).
- Quem já tem tenant entra **direto** nesta URL.
- Usuários em `/users` (permissão `users`): listar/criar/editar/excluir via Formable; na criação quem tem `users` pode informar a senha (opcional: sem senha, a conta nasce sem senha e não verificada). Convite (e-mail; o colega define a senha) fica para depois. O colega **não** ganha Platform::User. Se quiser um ambiente próprio, cadastra-se no portal à parte.
- Home do tenant (`/`): com projeto atual, redireciona para `/{identifier}`. Sem projeto acessível: Open Projects se tiver `projects`; senão copy de sem acesso. Não lista projetos. O item Home da sidebar (e o lockup) aponta para o projeto atual quando existe.
- Home do projeto (`/{identifier}`): a home visível. Título com o nome do projeto; modelos publicados visíveis como destinos, na mesma lista que o catálogo Models se tiver `schema` (com a quantidade de rascunhos, quando houver). Vazio: uma linha com o lede; o catálogo Models continua na lista se `schema`.
- Recentes na home: até 5 cards dos **menus** que a pessoa abriu (Projects, Models, modelos publicados, Users, Groups, Roles, Emails, Settings, Account). Cookie host-only `recent_nav` (sem `Domain`); o chrome grava quando a tela do menu aparece, a home lê. Nunca um registro (show/edit/new). Some o card se o menu deixar de ser visível.
- Projetos: página própria (`/projects`), item da sidebar **abaixo de Home**.
- Grupos e papéis são do **tenant** (transversais). Uma role declara permissões **por projeto**.
- API gerada neste host, autenticando Organizations::User, se o tenant tiver o esquema ligado e a role tiver `api`.
- **E-mails enviados** (`/emails`, permissão `emails`, só `read`; o `owner` cobre pelo `manage *`, `members` não): lista somente leitura dos envios **deste tenant** (ver § E-mails enviados). O item “Emails” aparece com `emails:read`.
- **Settings** (`/settings`): menu transversal de parametrização do **produto** (casca tenant, padrão Account — um card por secção). Primeira secção: ligar/desligar JWT e Basic (`Access::Setting`; gravar exige `api:update`; o item de nav aparece com `api:read`). A API JSON destas flags continua em `/api/access`. Secções futuras (API keys, etc.) entram nesta página, cada uma com a própria permissão. Isto **não** é a conta (`/account`) nem o dashboard do portal. O admin tem `/settings` próprio no `admin.*` (plano de controle); abrir as settings de um tenant a partir do admin fica para depois.

### Admin (`admin.app.com`)

- Slug reservado: o resolvedor **não** trata como tenant. Só URL direta.
- Só membro de grupo **restrito** (`admin?`; seed `admins`). Login neste host; a sessão do apex não entra. Quem não é admin recebe a mesma recusa de credencial inválida. Telas autenticadas exigem `admin?` de novo a cada pedido. Acesso ao host **não** é uma permissão de catálogo.
- v1: home, organizações (lista do registry — recurso `organizations`), usuários do portal (`/users`, `platform_users`), grupos e papéis (`/groups`, `/roles`), e-mails enviados pela plataforma (`/emails`, recurso `emails`, só `read`; ver § E-mails enviados), conta do próprio staff, **Settings** (`/settings`). Detalhe de org mostra o plano (rótulo `test`/`standard`); editor de plano, logs: gancho. Settings do admin é a parametrização do **plano de controle** (feature flags, tetos, grupo padrão do portal — o TODO actual). Padrão Account: um card por secção. **Não** é a ficha de uma org e **não** abre o SQLite do tenant. Ver ou editar as `/settings` de um tenant a partir do admin fica para **depois**.
- Não gerencia modelos/registros do cliente. Sem módulo `Admin`: é o mesmo `Platform::User` e o overlay de autenticação do plano de controle. Papéis com recursos de staff só em grupos restritos; o grupo aberto `users` não carrega permissões de catálogo (ambiente do portal = ownership).

### Projeto

- Organizations::User com permissão `projects` cria: **nome**; o **`identifier`** é gerado (12 caracteres `[a-z0-9]`), único na organização, imutável. PK numérica como nos outros models. O projeto **pertence à organização**, não a um usuário — sem `created_by`.
- O seed do tenant **sempre** cria um projeto (identifier aleatório, nome = nome de exibição da org). Sempre existe pelo menos um; não se apaga o último.
- Não cria banco novo. Grava no SQLite do tenant.
- Criador que ainda não é tenant owner recebe `manage` em `*` **daquele** projeto (escopo `all`). Quem já está em `owners` já tem acesso total.
- Listar e criar em `/projects`. Ver o registro em `/projects/{id}` (PK). O **identifier** é a raiz do produto (`/{identifier}/…`), não a ficha do projeto. Arquivar/excluir (quem tiver permissão), nunca o último.
- O ambiente trata **um** projeto por vez. Páginas transversais não levam identifier: `/`, `/projects`, `/users`, `/groups`, `/roles`, `/settings`, `/account`, login e senha. O resto (modelagem, registros, e o que a sidebar do produto apontar) vive em `/{project_identifier}/…`.
- Quem pode ver/selecionar um projeto é o **Checker** (`permitted_project_identifiers`). O seletor e `Project.visible_to` só listam esses. Pedido a `/{identifier}/…` sem permissão naquele projeto → 403; modelo inexistente para quem tem acesso → 404.
- Contexto atual (rótulo do seletor em página transversal): cookie host-only `project_identifier` (mesmo critério do `session_token`). Pedido a `/{identifier}/…` atualiza o cookie. Ausente ou inválido → o primeiro projeto permitido (id).
- Seletor na sidebar (casca compartilhada, no v1 só o tenant preenche): entre lockup e busca, a mesma caixa da busca. daisyUI `select` nativo (como idioma/aparência). Rótulo = nome do projeto atual. A lista mostra os visíveis; escolher um navega para `/{identifier}` (contexto do produto) e grava o cookie. Portal e admin omitem o slot. Trilho colapsado: o mesmo select, estreito.

### Modelagem

Quem tem `schema` no projeto (tenant owners têm):

- Cria modelo pelo **nome de exibição**. O **identifier** é gerado (slug do nome + sufixo aleatório, p.ex. `anotacao_ab12cd`). Teto de publicados no plano teste; sem teto no padrão.
- Identifier do modelo e de cada atributo: `[a-z][a-z0-9_]*`, 2–64 caracteres. O do modelo é automático e só se edita internamente; o do atributo é a normalização do nome (com `_2` em colisão). Único no projeto (modelo) ou no modelo (atributo). O identifier do modelo entra em `/{project}/{model}` e `/api/projects/{project}/{model}`; o do atributo é a coluna SQLite e a chave JSON. Identifiers reservados do modelo: `models`, `new`, `edit`, `publication`, `attributes`. Do atributo: `id`, `created_at`, `updated_at`, `owned_by_id` — esses campos já existem na tabela física na publicação e **não** se cadastram no catálogo.
- Atributos: nome; tipo; obrigatório; único. Tipos: texto, inteiro, decimal, booleano, data, data/hora, enumeração, arquivo, relação. Enumeração: cada valor tem uma cor de estado do tema (`ghost`, `info`, `success`, `warning`, `error`, `neutral`, `primary`). Depois de aplicar o atributo, os nomes ficam; a cor ainda edita. A API de descoberta continua a listar só os nomes. Modelos Formable (não publicados) declaram o mesmo `kind` e, em enumeração, as cores em `listed_by types:`.
- Relação: aponta para **outro modelo** (não para um registro) e para o tipo. Só se configura no modelo que fica com a FK. v1: **N:1**, **1:1** (N:1 + unique na FK) e **N:N**. Não há “1:N dono da chave” — o inverso aparece na leitura/UI.
- Flag **modelo com dono**: na criação do registro, preenche o Organizations::User dono. Modelos auxiliares N:N herdam a flag do modelo principal. Teto 30 conta modelos `published` + `publishing` **exceto** auxiliares N:N.
- Um CTA no editor: **Save** com alterações de ficha ainda não persistidas; **Publish** quando o rascunho ou atributos/dono já gravados ainda não foram aplicados. Status: `draft` → `publishing` (job) → `published` ou `error`. Só então existem tabela, UI e API de **registros** (CRUD é o checkpoint seguinte; a sidebar Models abre o catálogo, não a lista de registros). A primeira publicação bem-sucedida trava o identifier do modelo e grava `published_at`. Atributos aplicados (`applied_at`) não mudam identifier/tipo. Recusa no publish, não no create.

N:N gera um **modelo auxiliar** (flag `junction`) na mesma listagem, distinguido como auxiliar; não grava FK em X e Y — os dois apontam para o auxiliar. O auxiliar aceita atributos extra como um modelo normal (ex. horário numa Consulta). Unique no atributo N:N significa **par único** opcional no auxiliar (desligado por omissão, para permitir várias linhas do mesmo par). Sem N:N aninhado no auxiliar. A tabela do auxiliar materializa na publicação do modelo que define a relação; depois disso o auxiliar publica mudanças aditivas como um modelo normal.

Regras v1: identifier do modelo imutável após a primeira publicação; identifier único por projeto; publicar só aceita mudanças **não destrutivas** (modelo novo, atributo opcional novo, relação N:1, 1:1 ou N:N nova). Proibido: remover atributo ou modelo, renomear identifier, mudar tipo, tornar obrigatório um campo que já tem nulos, unique em coluna com duplicatas.

Diagrama: [modelagem.md](../architecture/diagrams/modelagem.md).

### CRUD web

`/{project_identifier}/{model_identifier}` em `{slug}.app.com`

- Lista paginada, new/edit/show, delete com confirmação. Recorte `own`/`all` quando o modelo tem dono.
- Arquivo: upload na UI → Active Storage (direct upload só com sessão no host tenant, rate limit 30/3 min por usuário; autorização de recurso no attach); a página mostra o anexo. O download — o URL da página e o `url` da API — revalida a mesma leitura do registro (cookie de sessão do tenant, ou JWT/Basic que passaria no GET) e expira em 10 minutos. Sem credencial: 401. Sem `read`: 403. Fora de `own`: 404. Portal, admin e o cookie de Platform::User não devolvem os bytes. Blobs unattached há mais de 2 dias são purgados no recurring de produção.
- Relação N:1 / 1:1: seletor dos registros visíveis da classe alvo (permissão + escopo). N:N: seleção múltipla em X/Y; atributos extra no CRUD do auxiliar.
- Papéis escondem ações na UI; o servidor ainda autoriza o POST.
- Hotwire. Decisão de widget (select vs busca) na fatia de UI, não aqui.

### Acesso (dentro do tenant)

Grupos e papéis são **transversais** aos projetos. O recorte por projeto está na **permissão**, não numa cópia de usuários por projeto.

```
Organizations::User ── memberships ── Group ── group_roles ── Role ── permissions
                                          (projeto × recurso × ação × escopo)
```

- Grupo `owners` / papel `owner`: `manage` em `*` em **todo** o tenant, escopo `all`, inclui `api`.
- Grupo `members`: papel mínimo — `groups` `read` com escopo `own` (ver os próprios grupos; sem papéis nem resto do produto). Tenants já provisionados recebem essa linha na migration tenant `EnsureMemberGroupsReadBaseline` (via `db:prepare`).
- Owner (ou quem tem `users` / `groups` / `roles`) cria usuários, grupos e papéis. Permissões só allow.
- Grupos e papéis têm **nome** (rótulo) e **identifier** opaco (`Tenancy::Identifier`, como em Project). Seeds usam identifiers fixos protegidos (`owners`/`members`, `owner`/`member`).
- Recursos **transversais** (`users`, `groups`, `roles`, `projects`, `api`) só com `project: "*"` — não se amarram a um projeto. `api` é o gate JWT/Basic; o que a API pode fazer nos models segue as mesmas linhas de recurso da UI (`schema` / modelo / `*`).
- Escopo `own` em `users`: usuários que já pertencem a grupos que o ator pode ler (não o tenant inteiro). Em `groups`: só grupos em que o usuário é membro. Em `roles`: só papéis ligados a esses grupos. `all`: qualquer registro. Quem edita membros/papéis de um grupo precisa cobrir (`covered_by?`) todos os papéis daquele grupo — impede auto-escalada entrando num grupo mais poderoso. Não se apaga o último owner nem a própria conta na tela de usuários. A edição do grupo busca membros e papéis no servidor (o mesmo picker da relação N:N, no máximo 20) e grava a seleção em `member_ids` / `role_ids`. O show do grupo e a conta seguem `Formable::RelationList` só leitura. O show do usuário no tenant e no admin lista, nesse mesmo `RelationList` só leitura, os grupos dessa pessoa que o ator pode ler, com link para a ficha do grupo. A account do portal e a do admin seguem sem essa lista.
- Recursos de **produto** (`schema`, identifiers publicados) vivem por projeto (ou `project: "*"` para todos). A matriz na UI separa Geral vs um card por projeto.
- UI e API usam o mesmo `Authorization::Checker` (catálogo do Access). Permissões transversais (`users` / `groups` / `roles` / `projects` / `api` em `project: "*"`) **não** contam como acesso a todo identifier de projeto no seletor/`/{identifier}`.

Portal: Platform::User autenticado só vê a org em que é `created_by`. Admin: staff vê todas. Autenticado no tenant sem permissão no projeto → 403. Modelo inexistente para quem tem acesso → 404. Sessão do portal em `{slug}.app.com` → não autenticado. Cookie HTML não autentica `/api`. Platform::User não obtém JWT nem passa em Basic.

### E-mails enviados

Cada envio de `ApplicationMailer` grava **só metadados** na persistência de quem enviou: `platform_mail_deliveries` (sem tenant corrente: plano de controle) ou `organizations_mail_deliveries` (com tenant corrente: o SQLite daquele tenant). Colunas: `mailer` (`PasswordsMailer#reset`), `subject`, `to_address`, `status` (`sent`/`failed`), `error_class`, `error_message` (truncada, endereços mascarados), `message_id`, `request_id`, `created_at`. **Nunca** corpo, headers, link com token nem código: o link de reset e o código de login são credenciais. Só se acrescenta; não há rota nem método público de edição ou exclusão.

- **“Enviado” = o servidor SMTP aceitou a mensagem.** Não significa que chegou na caixa de entrada; bounce, abertura e clique não existem no v1. A UI não promete entrega.
- Falha de envio: `failed` com classe e mensagem; a excepção é **relançada** e o `MailDeliveryJob` continua a registrá-la no log. Falha ao gravar o registro é reportada (`Rails.error`) e não impede o envio nem esconde o erro original.
- O admin lê só os e-mails da plataforma; os de cada tenant só aparecem no próprio `/emails` (o staff não abre o SQLite do tenant).
- Telas: lista com data, status, destinatário, assunto e mailer; filtro por status; busca em destinatário, assunto e mailer; ordenação por data (mais recente primeiro); ficha com o erro. Sem filtro por intervalo de datas, reenvio, exportação nem alertas.
- **Retenção de 90 dias** (`SentMailLog::RETENTION`): um job recorrente por persistência, todo dia (recurring em produção), em lotes: `Platform::PurgeMailDeliveriesJob` no plano de controle e `Organizations::PurgeMailDeliveriesJob` em cada tenant (`Tenancy::Record.tenants`, cada um no seu SQLite); a falha de um tenant (inclusive ao abri-lo) não para os outros, e a do plano de controle não impede os tenants.

### Credencial (senha e e-mail verificado)

`Platform::User` e `Organizations::User` guardam `password_digest` (**pode ser nulo**) e `email_verified_at` (nulo = não verificado). Linhas existentes seguem com senha e não verificadas.

- Conta **sem senha** é estado válido: criar sem `password` funciona (login de staff **não muda**: continua a exigir senha; o cadastro público aceita senha opcional, ver Portal). Com `password` presente valem confirmação e o limite de 72 bytes.
- Todo `authenticate_by` com digest nulo devolve `nil` **com custo de bcrypt igualado** (comparação fictícia): nenhuma resposta mais rápida revela conta sem senha. Login HTML, `POST /api/tokens`, Basic em `/api` e Basic no download de anexo respondem como credencial inválida.
- Account por estado da credencial (portal e tenant): **com senha** ⇒ trocar (nova + confirmação + **senha actual**, sempre, mesmo com autenticação recente); **sem senha** ⇒ "Definir senha" (nova + confirmação, **sem** campo de senha actual), que exige **autenticação recente**, senão redireciona à reautenticação. Definir mantém a Session actual e revoga as outras. `password_challenge` só vale quando **já havia** senha. O staff (`admin.*`) mantém o Account de hoje (só trocar, sem reautenticação nem códigos): `AccountSettings` expõe capacidades por superfície. `PATCH /api/account` não define a primeira senha: quem chega à API já tem senha (Basic/JWT), então a actual segue obrigatória. Quem tem `users` pode definir a senha pela ficha em `/users` (tenant e admin); isso revoga as Sessions HTML desse usuário.
- Reset de senha (`/password`, portal e tenant) serve a "esqueci" e a "definir": conta sem senha recebe o mesmo link; assunto, texto do e-mail e título da tela de escolha adaptam-se ao estado (Redefinir/Definir). A resposta continua neutra (mesmo toast, sem revelar se o e-mail existe). Concluir verifica o e-mail e revoga todas as Sessions.
- Provisionamento copia `password_digest` (nulo ou não) e `email_verified_at` do `Platform::User` para o owner.
- Prova de posse do e-mail: o código da secção abaixo (Account) ou a conclusão de um reset de senha (`verify_email!`, portal e tenant). Verificar quem já está verificado é no-op.

### Código por e-mail e verificação

Primitiva de **código de uso único** (`platform_email_codes` no banco da plataforma, `organizations_email_codes` em cada tenant; um concern partilhado, sem tabela polimórfica entre bancos). Usos (`purpose`): `verify_email` e `reauthenticate` (Account), `sign_in` (login por código, portal e tenant) e `sign_up` (cadastro do portal; sem `user_id`, o código é chaveado pelo e-mail e leva a conta em `payload`).

- 6 dígitos (CSPRNG), TTL 10 min, guardado só como HMAC ligado a tabela, usuário, purpose e e-mail; comparação em tempo constante. Máx. 5 tentativas (contadas de forma atómica; a 5.ª errada queima o código), uso único, e emitir de novo para o mesmo (usuário, purpose) apaga os anteriores. Código de outro usuário, purpose ou tenant nunca valida.
- `AuthMailer#code`: o código vai **só no corpo** (texto + HTML, `en` e `pt-BR`), nunca no assunto, sem link; informa a validade e "ignore se não foi você". O código **nunca viaja como argumento de job**: o pedido enfileira `Authentication::EmailCodeJob` com classe do usuário, e-mail, purpose, IP e o vínculo (e, no cadastro, o `payload` com nome e digest); o código nasce dentro do `perform` (`issue` + `AuthMailer.code(...).deliver_now`), então `solid_queue_jobs.arguments` e `failed_executions` não o guardam. O job recebe o e-mail (não o usuário) e procura a conta ele mesmo: existindo ou não, o pedido faz o mesmo trabalho e o tempo de resposta é igual. O código nunca vai para o log: `filter_parameters` (`code`, `code_digest`), argumentos do job não são logados e o log de mail não imprime a mensagem. Linhas expiradas há mais de 1 dia são apagadas ao emitir. O código só vale se o `email` da linha ainda for o do usuário.
- Limites (`rate_limiting` + `Rails.cache`): 1 pedido a cada 60 s e 5 por hora por e-mail; 10 pedidos e 20 verificações a cada 3 min por IP. Excedido: toast `rate_limited` (429 em Turbo Stream), nada é enviado.
- Account (portal e tenant; **não** staff): o e-mail aparece só leitura com o estado verificado/não verificado. Não verificado: **Enviar código** (`POST …/account/email_code`) e campo para digitá-lo (`PATCH …/account/email_code`); sucesso grava `email_verified_at` e dá toast. Sem `ApplicationMailer.configured?` o cartão some e os endpoints respondem 404.
- **Login por código** (portal `/login/code`, tenant `/login/code`; nunca `admin.*`): a tela de login tem a ação "Entrar com código" (oculta sem `ApplicationMailer.configured?`; os endpoints respondem 404). Pedir (`POST`) aceita **qualquer** e-mail e responde **igual** (redirect para a tela do código, sem diferença de status, corpo ou enfileiramento); o código só é enviado se a conta existe. Cookie assinado `sign_in_code` (`httponly`, host-only, expira em 10 min) guarda e-mail, um nonce aleatório (entra no HMAC do código) e as tentativas erradas: outro navegador, outro host ou cookie ausente falha como código errado (ausente volta ao pedido). 5 erros no navegador (ou 5 na linha) voltam ao pedido, igual para e-mail inexistente. Reenvio (`POST` sem e-mail, usa o cookie) e "usar outro e-mail" respeitam os limites acima. Código certo ⇒ `email_verified_at` preenchido (a senha, se houver, fica) ⇒ `start_new_session_for` ⇒ destino normal pós-login. Conta de staff entra no portal como qualquer `Platform::User`; `/api` ignora o código.
- **Cadastro com código** (`/signup/code`, só portal): `GET` tela do código, `POST` reenvia (a conta guardada vem do `payload` do código anterior; sem ela volta ao `/signup`), `PATCH` confere e cria a conta. Mesmo cookie (`sign_up_code`) e mesmos limites.
- **Não é MFA.** O código por e-mail é factor único, equivalente ao reset de senha: não eleva o nível da senha nem se vende como segundo fator. Decisões e alternativas: [ADR 0001](../architecture/decisions/0001-codigo-por-email.md).

### Google (portal)

OpenID Connect pelo fluxo de código (`omniauth-google-oauth2` + `omniauth-rails_csrf_protection`), **só no apex**: nos hosts `admin.*` e `{slug}` os caminhos `/auth/…` respondem 404 e o login do tenant e do staff não tem o botão. O Google não autentica o `{slug}` nem o `admin.*`: o owner do tenant, criado sem senha, entra por código.

- **Disponibilidade:** credentials `google.client_id` e `google.client_secret` (ou `GOOGLE_CLIENT_ID` / `GOOGLE_CLIENT_SECRET`). Sem elas não há botão, card, middleware nem rotas (404). A URI de redirecionamento registrada no Google é `https://<apex>/auth/google_oauth2/callback` (em desenvolvimento, `http://conectar.localhost:3000/auth/google_oauth2/callback`).
- **Fluxo:** o botão "Continuar com o Google" (login e cadastro) faz `POST /auth/google_oauth2` com o token CSRF do Rails (GET responde 404); `state` validado pela gem; `iss`, `aud` e `exp` do ID token verificados; `scope` fixo (`openid email profile`), sem `state`, `scope` ou `redirect_uri` vindos do pedido. A identidade é o `sub` (`uid`), nunca o e-mail. Falha do provedor, consentimento negado ou `state` inválido: redirect ao login com **uma** mensagem genérica (o motivo fica só no log).
- **Tabela `platform_identities`:** `platform_user_id`, `provider`, `uid`, únicos `(provider, uid)`. Uma identidade por provedor e conta. Só o portal as tem.
- **Callback sem sessão:** (1) identidade existente ⇒ entra como o usuário dela; (2) sem identidade e sem conta com esse e-mail ⇒ se o Google diz `email_verified`, cria o `Platform::User` (verificado, **sem senha**, nome do perfil, grupo padrão) e entra, sem o código de e-mail (o Google é a prova); (3) conta local com e-mail **verificado** e Google `email_verified` ⇒ vincula, entra e envia o aviso `IdentityMailer#connected` (job; sem código nem segredo); (4) conta não verificada, ou `email_verified` falso **ou ausente** ⇒ recusa com mensagem para entrar por outro método e conectar o Google em Account. Entra sempre por `start_new_session_for`.
- **Account → Contas conectadas** (portal): **conectar** (`POST /auth/google_oauth2` com a Session logada) e **desconectar** (`DELETE /dashboard/account/identities/:id`) exigem autenticação recente (senão vão à reautenticação) e revogam as outras Sessions. O e-mail da conta não muda (é imutável) e o do Google pode ser outro. Um `sub` já ligado a outra conta é recusado. Desconectar só é permitido se sobrar outro método: senha definida **ou** e-mail verificado com `ApplicationMailer.configured?` (login por código); senão a recusa explica.

### Sessão HTML

Cookie host-only `session_token` (permanente no cliente; a política vive no servidor). Nas três superfícies (portal, staff, tenant), com a Session daquela identidade:

- TTL absoluto **14 dias** desde `created_at`; idle **7 dias** desde a última actividade na Session.
- Pedido com sessão expirada: apaga o cookie, destrói a linha, trata como não autenticado (redirect ao login da superfície).
- Troca de senha na conta (autenticado): mantém a Session actual e revoga as outras daquela identidade.
- Todo login HTML (senha, código, Google, cadastro confirmado) cria a Session só por `start_new_session_for`; entrar com código não revoga outras Sessions.
- Reset de senha, `StaffCredentials.sync!` quando o digest muda, ou senha definida por outrem: revoga **todas** as Sessions HTML desse utilizador.
- Logout destrói só a Session do cookie actual.
- **Sessões activas** (card em Account do portal e do tenant; staff não tem): lista as Sessions vivas (dentro do TTL e do idle) do próprio usuário com criada, última actividade, navegador/sistema derivados do `user_agent` (só nomes conhecidos; o header cru nunca é mostrado) e IP, e marca a actual. `last_seen_at` avança no máximo uma vez por minuto. Revogar uma Session (`DELETE …/account/sessions/:id`) destrói a linha e o cookie dela deixa de valer; revogar a actual equivale a sair (confirmação em modal, sem toast). "Sair de todos os outros" (`DELETE …/account/other_sessions`) exige autenticação recente (redireciona à reautenticação) e mantém a actual. Id de outro usuário, de outro ambiente ou de Session expirada: 404. Toast de sucesso nas revogações.
- **Autenticação recente:** `platform_sessions` e `organizations_sessions` têm `authenticated_at`, preenchido ao criar a Session (todo login passa por `start_new_session_for`) e actualizado numa reautenticação. "Recente" = até **10 minutos**. Ações sensíveis sem senha actual a confirmar (hoje: definir a primeira senha) redirecionam para a página de reautenticação quando vencida.
- **Reautenticação** (portal `GET /dashboard/account/reauthentication/new`, tenant `GET /account/reauthentication/new`; `POST …/reauthentication` confere; `POST …/reauthentication/code` envia o código): oferece **senha** (se a conta tiver) e **código por e-mail** (se `ApplicationMailer.configured?`; código de purpose próprio, mesmos limites e TTL do código de verificação, não é MFA). O Google **não** é método de reautenticação (só senha ou código). Sem nenhum método a tela diz isso; sem mail os endpoints do código respondem 404. Sucesso volta ao `return_to`, aceito só se for path interno (sem host, esquema nem `//`); senão vai para Account. Staff não tem esta página.

JWT/API: inalterado (Basic cai na hora ao trocar senha; Bearer até `exp`).

### Transversal

- Mutação HTML bem-sucedida (create/update/destroy de listagens Formable, publish de modelo, pedir/cancelar ambiente no portal) mostra toast de sucesso; falha continua em toast/alert ou erros no form/modal. Sem toast de sucesso em login/logout.
- Query de negócio de um tenant nunca lê o SQLite de outro.
- Sem contexto de tenant, não há query tenantada.
- Projetos no mesmo tenant isolam-se por identifier / prefixo de tabela / RBAC.
- Toda ação em recurso de projeto é autorizada no servidor.
- Logs sem senha, token JWT nem header `Authorization`.
- Id numérico de registro não é único na plataforma. URLs levam host (slug) + identifier de projeto.
- Cache, jobs e GlobalID carregam o tenant (gem). Teste deve falhar se um job vazar para outro tenant.

## URLs

### Portal — `app.com`

| Caminho | Uso |
| --- | --- |
| `/` | landing / home |
| `/pricing` | estático, **depois**; v1 pode 404 ou omitir |
| `/signup` | cadastro Platform::User (sem slug) |
| `/login` | sessão Platform::User |
| `/auth/google_oauth2` (`POST`), `/auth/google_oauth2/callback`, `/auth/failure` | Google no portal; só com credentials, 404 sem elas |
| `/password` | reset de senha do **portal** |
| `/dashboard` | home autenticada: resumo do que importa (v1 placeholder) |
| `/dashboard/organization` | o ambiente (steps + create; em `success`, nome + URL) |
| `/dashboard/plan` | catálogo GET: teste (default, tetos) e padrão (sem tetos de contagem); solicitar padrão desabilitado |
| `/dashboard/account` | nome, sobrenome, e-mail (só leitura, verificado/não e código de verificação), senha (trocar, ou definir se não houver), locale, aparência |
| `/dashboard/account/identities/:id` (`DELETE`) | desconectar uma conta conectada (Google) |
| `/dashboard/account/reauthentication/new` | confirmar a identidade (senha ou código) para ação sensível; `?return_to=` interno |

Sem `/projects`, sem `/api`. Sem link para `admin`.

### Admin — `admin.app.com`

| Caminho | Uso |
| --- | --- |
| `/` | home do plano de controle (v1 placeholder) |
| `/login` | sessão staff (mesmo `Platform::User`) |
| `/account` | conta do staff |
| `/settings` | parametrizações do plano de controle (flags; secções futuras) |
| `/organizations` | todas as orgs, metadados (nome, slug, status, plano, criador) |
| `/organizations/{id}` | detalhe; ganchos de plano/pagamento |
| `/users` | Platform::User (lista/criar/editar; e-mail só na criação; senha opcional na criação; senha em branco na edição mantém a atual; a ficha mostra senha definida/não e e-mail verificado/não) |
| `/groups` | grupos do plano de controle (membros e papéis) |
| `/roles` | papéis e permissões do plano de controle (catálogo fechado; sem project/scope) |
| `/emails` | e-mails enviados pela plataforma (somente leitura; `/emails/{id}` traz o erro quando `failed`) |

### Tenant — `{slug}.app.com`

| Caminho | Uso |
| --- | --- |
| `/login` | sessão Organizations::User |
| `/password` | reset de senha do **tenant** |
| `/account` | nome, sobrenome, e-mail (só leitura, verificado/não e código de verificação), senha (trocar, ou definir se não houver), locale, aparência |
| `/account/reauthentication/new` | confirmar a identidade (senha ou código) para ação sensível; `?return_to=` interno |
| `/` | home do tenant (conteúdo depois) |
| `/projects` | lista de projetos do tenant (criar; teto 5 no plano teste) |
| `/users` | Organizations::User (criar com e-mail e senha opcional, e-mail só leitura na edição; a ficha mostra senha e e-mail verificado; teto 15 no plano teste) |
| `/groups` | grupos do tenant (RBAC) |
| `/roles` | papéis e permissões do tenant (RBAC) |
| `/emails` | e-mails enviados por este tenant (somente leitura; `/emails/{id}` traz o erro quando `failed`) |
| `/settings` | parametrizações do produto (JWT/Basic; secções futuras) |
| `/{identifier}` | home do projeto atual (conteúdo depois) |
| `/{identifier}/models` | modelagem |
| `/{identifier}/{model}` | lista de registros |
| `/{identifier}/{model}/new` | criar |
| `/{identifier}/{model}/{id}` | ver |
| `/{identifier}/{model}/{id}/edit` | editar |

### API (só no host do tenant)

| Caminho | Uso |
| --- | --- |
| `/api/tokens` | emitir JWT (e-mail/senha do Organizations::User) |
| `/api/access` | flags JWT/Basic do tenant (`GET`; `PATCH` com `api:update`) |
| `/api/projects/{identifier}/{model}` | coleção |
| `/api/projects/{identifier}/{model}/{id}` | item |

A API **mantém** o segmento `projects`. Só a UI web usa `/{identifier}/…` sem esse prefixo. Apex e `admin` não roteiam `/api` (404).

## Isolamento

1. **Processo compartilhado** — uma app Rails, três hosts.
2. **Organização (tenant)** — arquivo SQLite distinto + prefixo de blobs no storage.
3. **Projeto** — partição lógica no mesmo arquivo (`identifier`, prefixo de tabela, RBAC).
4. **Identidade** — Platform::User e Organizations::User em schemas e bancos diferentes.

Query de negócio do tenant exige `current_tenant` (a gem deve falhar se faltar).

```
storage/
  untenanted.sqlite3          # plano de controle
  tenants/<org-tenant-id>/main.sqlite3
  tenants/<org-tenant-id>/    # blobs Active Storage, isolados
  cache, queue, cable (Solid)
```

Path exato: `database.yml` + GUIDE da gem + config do Active Storage. Volume de produção: [infra.md](../guides/infra.md).

A gem `activerecord-tenanted` resolve o arquivo pelo slug do host. Apex e `admin` usam só o SQLite untenanted. Cada tenant é transparente para o outro: no processo, com `current_tenant` certo, as queries não vêem o vizinho.

## API gerada

Host: `{slug}` (nunca apex, nunca `admin`). JSON. Sem XML, sem cookie, sem HATEOAS, sem webhooks. Modelagem (schema) **não** entra pela API. Identifiers de grupo e papel na URL aceitam as seeds (`owners`, `members`, `owner`, `member`).

### Rotas estáticas

| Método | Caminho | Ação |
| --- | --- | --- |
| POST | `/api/tokens` | emitir JWT (`email`/`password`; sem envelope `data`) |
| GET, PATCH | `/api/account` | conta do ator (sem permissão `users`); traz `password_set` e `email_verified`; `email` igual ao actual = no-op, diferente = 422 |
| GET, PATCH | `/api/access` | flags JWT/Basic; PATCH exige `api:update`; omitir chave = manter |
| GET, POST | `/api/users` | Organizations::User (`users`, `project: "*"`); `password` opcional no POST; o usuário traz `password_set` e `email_verified` (booleans) |
| GET, PATCH, DELETE | `/api/users/{id}` | id numérico; PATCH: `email` imutável (igual = no-op, diferente = 422) |
| GET, POST | `/api/projects` | ficha; POST só `name` |
| GET, PATCH, DELETE | `/api/projects/{identifier}` | GET inclui `models[]` publicados (descoberta) |
| GET, POST | `/api/groups` | tenant-wide (`groups`, `project: "*"`) |
| GET, PATCH, DELETE | `/api/groups/{identifier}` | GET de quem pode update devolve `member_ids` e `role_identifiers` atuais; omitir chave = manter; `[]` = esvaziar |
| GET, POST | `/api/roles` | tenant-wide (`roles`, `project: "*"`) |
| GET, PATCH, DELETE | `/api/roles/{identifier}` | GET de quem pode update devolve `permissions[]`; omitir = manter; `[]` = esvaziar **só** se o ator cobre o papel |

### Records gerados

Base: `/api/projects/{project_identifier}/{model_identifier}`. Identifiers são strings. Um controlador genérico resolve o catálogo, autoriza, valida e persiste. Sem arquivos Ruby por modelo do usuário. Modelo só aparece aqui **depois de publicado**.

| Método | Caminho | Ação |
| --- | --- | --- |
| GET | `/` | listar |
| POST | `/` | criar |
| GET | `/{id}` | ler |
| PATCH | `/{id}` | atualizar |
| DELETE | `/{id}` | excluir |

`{id}` do registro pode ser o id interno do item; o que não é numérico de banco na URL é o **projeto** (e o modelo).

### Autenticação (por tenant)

Credenciais = Organizations::User (e-mail/senha) e, no Basic, o mesmo par. Conta sem senha nunca autentica (401 igual a credencial inválida). `Platform::User` e cookie HTML não valem. Cookie em `/api` não cria sessão; `Authorization` Bearer **ou** Basic (os dois no mesmo pedido → 400). Padrão ao criar o tenant: **os dois esquemas ligados** (`Access::Setting`). Esquema desligado → 401 sem `authenticate_by` / sem verificar JWT. Flags no tenant, não no projeto.

| Esquema | Header / fluxo |
| --- | --- |
| JWT | `POST /api/tokens` com e-mail e senha → `Authorization: Bearer <jwt>` |
| HTTP Basic | `Authorization: Basic` + `base64(email:password)` em cada request; split no primeiro `:` |

`POST /api/tokens` **sempre 401** se não emitir (esquema off, senha errada, user inexistente, sem `api:read`). Sem oráculo 403. Recurso: credencial aceita **depois** `allow?(:api, :read, project: "*")` — falta `api` → **403**. `PATCH /api/access` exige também `api:update`.

API keys (token opaco no banco, tela de gestão): **gancho**. Quando existirem, entram como terceiro esquema no mesmo interruptor do tenant.

`Accept: application/json`. `Content-Type: application/json` em escrita (senão 415). `Content-Length` > 8 MB em escrita → 413. `Accept: text/html` ainda responde JSON.

JWT: claims `sub` (id do Organizations::User), `tenant` (slug = `current_tenant`), `exp`. HMAC HS256 com `secret_key_base`. Sem refresh e sem denylist; TTL **1 hora**. Trocar a senha invalida Basic na hora; JWT vale até expirar.

Basic: só faz sentido em HTTPS (produção com `force_ssl`). Cada request revalida o digest. 401 sempre JSON. `WWW-Authenticate` **só** se a request já trouxe `Authorization`, anunciando os esquemas ligados.

Rate limit (3 min, `Rails.cache` + namespace do tenant): tokens 10/IP (todo POST, antes do bcrypt); Basic falha 10/IP (incrementa depois da falha, recusa antes); Basic ok 120/user; JWT inválido 30/IP; JWT válido 300/user; JSON de arquivo 30/user. 429 + `Retry-After`. SQLite busy → 503 `unavailable`.

Sem OAuth na API no v1.

### Corpo

- Escrita: chaves = identifiers dos atributos. N:1 e 1:1: id do registro relacionado (visível ao autor da request); a escrita aceita o identifier **ou** `{identifier}_id` (chave da leitura). N:N: `{identifier}_ids`.
- Arquivo na escrita, por atributo: `{ "filename", "content_type", "data": "<base64>" }`.
- Leitura de arquivo: `filename`, `content_type`, `byte_size`, `url` (não o base64 por padrão; não o blob no SQLite). O GET desse `url` expira em 10 minutos e exige a mesma credencial do GET do registro; o cookie de sessão do tenant também autoriza (é a leitura da show). Cookie do portal não. Sem credencial 401; sem permissão 403; fora de `own` 404. O corpo é o arquivo, com o `content_type` do blob.
- Lista: `{ "data": [ ... ], "meta": { "page", "per_page", "total" } }`. Default `per_page`: 25.
- Item e tokens: `{ "data": { … } }`. Tokens (entrada sem `data`): `{ email, password }` → `{ token, token_type, expires_in }` (200). Access: `{ "data": { jwt_enabled, basic_enabled } }`; omitir chave = manter. Erro: `{ "error": { "status", "code", "messages", "fields?" } }`. `code` estável em inglês (`unauthorized`, `forbidden`, `validation`, `rate_limited`, `payload_too_large`, `unsupported_media_type`, `unavailable`, …).

| Código | Quando |
| --- | --- |
| 200 | leitura/lista/patch **e** tokens |
| 201 | criação |
| 204 | delete |
| 400 | Bearer e Basic no mesmo pedido |
| 401 | sem credencial, inválida, JWT expirado, esquema desligado, tokens sem `api`, cookie só |
| 403 | Bearer/Basic **aceitos** sem `api` ou sem o recurso |
| 404 | modelo ou registro inexistente neste projeto (ou fora do escopo `own`) |
| 409 | unique (`:taken`) ou FK restrita (`:restrict_dependent`) |
| 413 | `Content-Length` > 8 MB |
| 415 | escrita que não é JSON |
| 422 | validação |
| 429 | rate limit |
| 503 | SQLite busy |

OpenAPI só se for gerado barato do catálogo. Não é prioridade.

**Não haverá webhooks.** Sem tabela de endpoints, sem worker de entrega HTTP, sem assinatura de payload para terceiros. Jobs internos (provisionar SQLite, publicar schema, Active Storage) não são webhook. Quem precisa de push faz polling.

## Schema, arquivos e evolução

Projeto e modelo na URL usam `identifier` (string), único no escopo certo. O id numérico do banco não aparece na URL pública.

Tipos v1 persistidos em coluna SQLite: texto, inteiro, decimal, booleano, data, data/hora, enumeração.

**Arquivo** não é `BLOB` SQLite. Active Storage guarda os bytes (disco em `storage/`, isolado por tenant); a tabela guarda a associação. Regras (obrigatório, MIME) no catálogo. Não usar serviço global único sem prefixo de tenant. `POST /rails/active_storage/direct_uploads` exige host tenant + sessão `Organizations`; `allow?` no attach. Purge diário de unattached (`config/recurring.yml`).

- **UI:** `file_field`, o controller faz `attach`.
- **API:** JSON com `filename`, `content_type` e `data` em base64. O servidor decodifica, valida tamanho/tipo e anexa.
- **Saída UI:** link ou preview. **Saída API:** metadados + URL (expirada ou autenticada).

Teto: 5 MB; PNG, JPEG, WebP, PDF. Gateway de objeto (S3) pode substituir o disco depois sem mudar o tipo de atributo.

Relações v1: N:1 e 1:1 (FK no modelo em que a relação foi configurada; 1:1 = unique). 1:N inverso na leitura/UI. N:N: modelo auxiliar (tabela de junção), sem FK em X/Y, atributos extra no auxiliar, unique de par opcional. Sem exigir migração destrutiva dos N:1 existentes.

Evolução v1: só operações não destrutivas (modelo novo, atributo **opcional** novo, relação N:1, 1:1 ou N:N nova). Publicar o resto deve ser rejeitado. Dois projetos no mesmo tenant não compartilham o mesmo nome físico de tabela.

Registro de modelo com dono: coluna/associação de plataforma para o Organizations::User dono, não um atributo editável do catálogo.

## Jobs

Solid Queue (e Solid Cache / Cable) no SQLite da app. Em produção inicial, `SOLID_QUEUE_IN_PUMA=true`. Redis/Sidekiq só se aparecer requisito que o Solid não cubra — aí é decisão nova em [../architecture/overview.md](../architecture/overview.md).

Jobs para trabalho lento: provisionar SQLite do tenant, publicar schema, processar uploads. Recorrente: purge dos registros de e-mail com mais de 90 dias (`config/recurring.yml`). Não para o request de login. Job de provisionamento corre o lock e a finalização (`processing` → `success` / `canceled` / `error`); o model só responde status e updates simples. **Não** logar `password_digest`. Se a org estiver `canceling`, o job grava `canceled` e para. Falha marca `error`. Nova tentativa 1 hora depois de `error` ou `canceled`. A tela do dashboard lê o status no request; o relógio de retry recarrega a página ao zerar.

## Testes

Como escrever e organizar: [../reference/testing.md](../reference/testing.md). CI: `bin/rails test` e `bin/rails test:system`.

Casos negativos obrigatórios: permissão negada, tenant errado, JSON 422, cookie do portal no host do tenant, código de e-mail de outro usuário/tenant/expirado/consumido, slug reservado (`admin`, `dashboard`), staff sem tenanted, JWT expirado / tenant errado, Basic inválido, esquema de API desligado no tenant, sem permissão `api`, Platform::User na API = 401, cookie HTML em `/api`, segundo ambiente no mesmo Platform::User, job vazando tenant, publicação destrutiva, recorte `own` furado.

System test só nos fluxos da banca (cadastrar → dashboard → criar ambiente → projeto → publicar modelo → CRUD de registro), não em cada flash. A API genérica tem testes de integração por verbo HTTP e código de status.

