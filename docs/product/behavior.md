# Produto — comportamento e contratos

Requisitos de comportamento, URLs, isolamento, API, schema, jobs e testes exigidos. Arquitetura: [../architecture/overview.md](../architecture/overview.md), [hosts-and-modules.md](../architecture/hosts-and-modules.md). Roadmap: [roadmap.md](./roadmap.md). Como documentar: [../guides/documentation.md](../guides/documentation.md).

## Mapa de leitura

| Tarefa | Secções |
| --- | --- |
| Portal / landing / dashboard | § Comportamento → Portal; § URLs |
| Tenant UI / RBAC / settings | § Comportamento → Tenant; § Isolamento |
| Admin / staff | § Comportamento → Admin |
| Login, conta, e-mail, Google, sessões | § Credencial; § Código por e-mail; § Google; § Sessão HTML (+ [ADRs 0001–0004](../architecture/decisions/)) |
| E-mails enviados | § E-mails enviados |
| Auditoria | § Auditoria |
| API JSON / tokens / envelope | § API (e contratos de status) |
| Schema / publicação / jobs | § Schema e jobs |
| O que testar (negativos, banca) | § Testes (+ [testing.md](../reference/testing.md) para *como*) |

## Comportamento

Atores: visitante, Platform::User (portal), staff (`admin.app.com`), Organizations::User (produto; em especial o grupo `owners`). Locale das telas: `pt-BR` e `en`. Identifiers e rotas em inglês.

### Portal (`app.com`)

- Landing / home. Navbar: Como funciona (`/#how-it-works`), Planos (`/#pricing`), Documentação (`/#documentation`, secção na home), Download (placeholder desabilitado; PWA/instalador **depois**). How-it-works: runway com pin+scrub (GSAP ScrollTrigger) — demo e copy do beat activo no mesmo stage (conta→ambiente→publicar→API); click seek alinha o scroll; `prefers-reduced-motion` cai em passos clicáveis sem pin. Chrome contínuo da demo (sem painéis formulário vazios). Planos: visitante — Teste com CTA Criar conta; autenticado — Teste com CTA Planos (`/dashboard/plan`); Padrão com CTA desabilitado “Available soon” / “Disponível em breve” (upgrade real fica **depois**; o dashboard ainda mostra Solicitar desabilitado). Hero: Ver como funciona (`/#how-it-works`, visitante ou autenticado); visitante — Criar conta na navbar desde `sm`, Entrar também desde `sm` excepto em `md`–`lg` (só Criar conta, por espaço com Download); autenticado — Dashboard na navbar.
- Cadastro público (v1 grátis): nome, sobrenome, e-mail e senha (com confirmação, obrigatórias; sem senha não há cadastro por esta tela). **Nada é criado antes do código** enviado por e-mail (`/signup/code`): o pedido valida os dados e guarda, com o código pendente, só o digest bcrypt (nunca a senha). Ao acertar, cria o `Platform::User` (verificado, grupo padrão `users`, papel `member` sem permissões de catálogo staff, com a senha escolhida) e inicia a Session. E-mail já em uso responde como um cadastro novo (tela do código, reenvio igual, nenhum envio), sem revelar a conta. Sem e-mail configurado (`ApplicationMailer.configured?`) o cadastro e o código por e-mail ficam indisponíveis: `/login` não avisa nada e mantém os links, e só a tela do método (`/signup`, `/login/code/new`) diz "indisponível no momento" (o `/signup`, se o Google estiver disponível, mostra só o botão do Google no lugar do aviso) (os demais endpoints respondem 404); o login por senha segue.
- Métodos de login: **portal** senha, código por e-mail ou Google; **tenant** senha, código por e-mail ou Google, cada um ligado ou desligado pelo owner em Settings → Autenticação ([§ Tenant](#tenant-slugappcom), [§ Google (tenant)](#google-tenant)); **staff (`admin.*`)** só e-mail e senha (rotas do código respondem 404 e não há botão). Detalhes do código na secção abaixo.
- **E-mail imutável** (portal, tenant e staff): grava-se só na criação da conta. Account e `/users` o mostram só leitura; a API recusa valor diferente do actual com `422` (`fields.email`) e aceita o igual (no-op). Caixa perdida ou e-mail errado = conta inacessível, risco aceito ([ADR 0002](../architecture/decisions/0002-credenciais-e-metodos-de-login.md)). O e-mail do staff vem do env (`CONNECTAR_STAFF_EMAIL`).
- Login/logout e reset de senha **só deste host**.
- Dashboard autenticado (`PortalController`): conta, planos (dois SKUs gratuitos; o teste é o default), criar ou acompanhar **o** ambiente por **ownership** (`created_by`) — não pelo recurso `organizations` do catálogo. Usuário **sem senha** só cria o ambiente se o login por código estiver disponível (o owner do tenant nasce sem senha e entra por código); senão a tela recusa e pede para definir uma senha. Sem UI de grupos/papéis na account — isso fica no admin. Trocar para o plano padrão pelo produto fica **depois** (o botão de solicitar existe, desabilitado).
- Assistente de configuração em `/dashboard` (`Portal::`), em quatro passos: Plano → Ambiente → Criação → Pronto. Sem ambiente: escolher o plano (Teste marcado, Padrão desabilitado, link para comparar), Continuar (`?step=environment`), nome e endereço com a prévia da URL; endereço em uso ou inválido volta ao passo com os valores e o erro abaixo do campo (`422`); sem senha nem código, o passo recusa e leva à conta. Pedido feito: o cartão `ProvisioningStatus` acompanha ao vivo (Turbo refresh) a fila (com Cancelar pedido), as fases com o percentual e o cancelamento; cancelado ou com erro mostra a espera em minutos (o botão volta sozinho quando libera) e depois Pedir de novo / Tentar de novo, que volta ao passo do ambiente. Pronto: `EnvironmentCard` de boas-vindas (endereço para copiar, Abrir e os próximos passos); o indicador de passos (todos feitos) só aparece na primeira vez que a sessão vê o ambiente terminar. Nas visitas seguintes a home mostra o mesmo cartão sem o indicador, até 3 visitas ou 7 dias desde que ficou pronto (o que vier primeiro: `ready_at`, `welcome_views`); depois vira um atalho compacto (nome, estado, Abrir e links para a ficha e o plano). A ficha (`/dashboard/organization`) e o plano ficam na navegação do portal. A ficha reúne em um cartão o endereço copiável, o plano como link, o identificador e a data de criação, com o link para Configurações do ambiente na nota abaixo.
- Staff **não** se cadastra aqui. Platform::User comum **não** entra em `admin.app.com`. Sem botão para o admin.

### Tenant (`{slug}.app.com`)

- Login/logout e reset de senha **deste host**, contra Organizations::User. O `/login` mostra só os métodos ligados em Settings → Autenticação (`password_enabled` e `email_code_enabled`, padrão ligados; `google_enabled`, padrão desligado): sem senha não há formulário e `POST /login` responde 404; sem código, `/login/code` responde 404; só com o Google, o botão fica no corpo do cartão. O código ainda exige e-mail configurado e o Google, credenciais.
- **Cadastro no tenant** (`/signup`, `authentication.sign_up_enabled`, padrão desligado): com ele ligado o `/login` leva a “Criar conta”; desligado, as rotas do cadastro respondem 404. Dois caminhos, cada um só com o seu método disponível: **por e-mail** (senha ou código ligado e e-mail configurado), com nome, sobrenome, e-mail e, se a senha estiver ligada, senha com confirmação; nada é criado antes do código (`/signup/code`, como no portal) e, sem a senha ligada, a conta nasce sem senha; **pelo Google** (Google ligado e credenciais), em [§ Google (tenant)](#google-tenant). A conta nasce verificada, no grupo padrão `members`, e entra com a Session; grava `account.signed_up` com o método. E-mail já em uso responde como um cadastro novo (tela do código, reenvio igual, nenhum envio), sem revelar a conta. Com o teto de pessoas do plano atingido, o cadastro aparece indisponível e os envios voltam ao `/signup`.
- Quem já tem tenant entra **direto** nesta URL.
- Pessoas em `/users` (permissão `users`; tela **Pessoas e acesso**, abas Pessoas · Grupos · Papéis sem números, cada uma só com leitura): lista em card (Pessoa, Grupos, Entrada, Último acesso, menu “…”), busca e filtro de grupo na query string, ficha ao lado em `/users?record=ID` (480 px, ↑↓, “Abrir” = `/users/:id`) e “Adicionar pessoa” num diálogo. Entrada: e-mail não verificado; senha e código (com envio de e-mail no host); senha; código por e-mail. No diálogo escolhe-se **código por e-mail** (padrão; indisponível sem `ApplicationMailer.configured?` e no admin) ou **definir uma senha agora**. Grupos, na ficha e no diálogo, só os que o ator edita **e** cujos papéis cobre; cada grupo alterado grava um evento `group.members_changed`; id forjado ⇒ 422 sem mudança. A conta é criada diretamente no tenant. O convite com aceite próprio está no [roadmap](./roadmap.md#v1x-após-a-landing). Se quiser um ambiente próprio, cadastra-se no portal à parte.
- Grupos em `/groups` (permissão `groups`, `scope: :own`): a mesma área **Pessoas e acesso**, aba Grupos actual. Cartões em até 3 colunas (nome, ícone keyhole nos protegidos, pilha de até 3 avatares com `+N`, até 2 papéis + `+N`), busca por nome sem contador na barra, páginas no rodapé, “Novo grupo” em diálogo. Ficha ao lado em `/groups?record=ID` (480 px, ↑↓, “Abrir” = `/groups/:id`): subtítulo o identifier, created noutro sítio; membros e papéis em combobox (vazio sem relação); cada PATCH leva `member_ids[]` **ou** `role_ids[]` (cada chave vale sozinha) e grava um evento `group.members_changed` / `group.roles_changed`; id forjado ou recusa do modelo ⇒ 422 sem mudança.
- Papéis em `/roles` (permissão `roles`, tenant com `scope: :own`; sem `roles:read` é 404): mesma área, aba Papéis. Cartões como os Grupos (keyhole nos protegidos, uma frase do que o papel faz, até 2 grupos + `+N`, pilha de pessoas), busca sem contador, páginas no rodapé, “Novo papel” em diálogo. A ficha ao lado (`?record=ID`) só lê (quem tem o papel por grupo, apagar); `/roles/:id` também só lê (o que o papel permite em frases, um cartão “sem permissão” por projeto que ele não alcança); a edição é `/roles/:id/edit`: nome e `PermissionMatrix` — Geral, “Todos os projetos” e um cartão por projeto, um aberto por vez, com cinco perfis (Sem acesso, Leitura, Edita os seus, Edita tudo, Administra) que só preenchem as caixas e “Personalizado” quando nenhum casa (o perfil se deduz das linhas salvas e nunca é enviado). Acima dos cartões, o resumo em frases acompanha as caixas (`POST /roles/:id/summary`, mesma permissão do `update`, nada é gravado): o que o papel salvo não diz aparece destacado e um círculo conta as alterações. Os cartões viram linhas com botões de alternar quando a matriz tem menos de 48rem. Descartar volta de onde a edição foi aberta. O servidor deriva `manage` das quatro ações e `{projeto, *, manage, all}` do projeto inteiro; as linhas que a matriz não mostra (`*` do ambiente, tabelas de junção) são preservadas. Admin igual, só com o cartão Geral e sem escopo.
- Home do tenant (`/`): com projeto atual, redireciona para `/{identifier}`. Sem projeto acessível: Open Projects se tiver `projects`; senão copy de sem acesso. Não lista projetos. O item Home da sidebar (e o lockup) aponta para o projeto atual quando existe.
- Home do projeto (`/{identifier}`): a home visível. Título com o nome do projeto; modelos publicados visíveis como destinos, na mesma lista que o catálogo Models se tiver `schema` (com a quantidade de rascunhos, quando houver). Vazio: uma linha com o lede; o catálogo Models continua na lista se `schema`.
- Navegação da sidebar (D1) nos três hosts, pelo `AppShell`: tenant Início, Projetos, **Tabelas** (os modelos publicados e Estrutura), **Equipe** (Pessoas e acesso, Atividade), **Configuração** (Configurações); admin Início, **Plataforma** (Organizações), **Equipe** (Pessoas e acesso, Atividade); portal Início, Ambiente e Plano, sem secções. Vocabulário e regra para itens novos: [style.md § Secções da sidebar](../reference/style.md#secções-da-sidebar). Um item de **área** (Pessoas e acesso = Usuários, Grupos, Papéis; Atividade = Auditoria, E-mails) aparece se alguma das suas telas é legível, leva à primeira legível e fica activo em qualquer uma delas; as outras entram na paleta com a área como dica. Secção sem item visível para o usuário não é renderizada. As secções são estáticas (sem recolher), o trilho mostra só ícones com tooltip e não há busca na sidebar; `chrome_collapsed` vale nos três hosts, `recent_nav` (que guarda também as áreas) e `project_identifier` no tenant ([style.md](../reference/style.md)).
- Recentes na home: até 5 cards dos **menus** que a pessoa abriu (Projects, Models, modelos publicados, Users, Groups, Roles, Emails, Settings, Account). Cookie host-only `recent_nav` (sem `Domain`); o chrome grava quando a tela do menu aparece, a home lê. Nunca um registro (show/edit/new). Some o card se o menu deixar de ser visível.
- Projetos: página própria (`/projects`), item da sidebar **abaixo de Home**. Cartões com busca por nome, até três tabelas visíveis e `+N`, projeto atual; busca e Novo projeto sem contagem de uso do plano; novo projeto em diálogo. Seleção em `?record=ID` abre a ficha de 480 px (↑↓, “Abrir”, fechar), mantendo a busca. Nome editável em diálogo, identifier só leitura com copiar, grupos com acesso limitados aos que o ator lê. Excluir exige confirmar o nome; o último projeto fica bloqueado com o motivo.
- Grupos e papéis são do **tenant** (transversais). Uma role declara permissões **por projeto**.
- API gerada neste host, autenticando Organizations::User, se o tenant tiver o esquema ligado e a role tiver `api`.
- **E-mails enviados** (`/emails`, permissão `emails`, só `read`; o `owner` cobre pelo `manage *`, `members` não): lista somente leitura dos envios **deste tenant** (ver § E-mails enviados). O item “Emails” aparece com `emails:read`.
- **Auditoria** (`/audit`, permissão `audit`, só `read`; o `owner` cobre pelo `manage *`, `members` não): lista somente leitura dos eventos **deste tenant**, com filtro por categoria e busca (ver § Auditoria). A área Atividade na secção Equipe tem abas Auditoria e E-mails enviados, visíveis respectivamente com `audit:read` e `emails:read`.
- **Settings** (`/settings`): menu transversal de parametrização do **produto** (casca tenant, mesma composição de Account: `SettingsLayout`, uma secção por assunto, salvar no rodapé dela). **Ambiente**: nome e endereço só leitura, plano e uso (no Teste, projetos, tabelas e pessoas contra o teto, com barra e aviso a partir de 80%, N:N não conta; no Padrão, só as contagens). **Autenticação**: linha Entrar com senha, código por e-mail e Google, e linha Cadastro com “Cadastro aberto” (`authentication.*`, [§ Tenant](#tenant-slugappcom), [§ Google (tenant)](#google-tenant)). Salvar recusa com 422 e a mensagem num toast se nenhum método de entrada ficar ligado ou se algum owner ficar sem como entrar (o código conta só com e-mail configurado, o Google só com credenciais). Sem e-mail configurado o código aparece desabilitado com o motivo; o cadastro, só sem e-mail **e** sem credenciais do Google; campos travados assim são ignorados no `PATCH`. **API**: ligar/desligar JWT e Basic (`Organizations::Setting`, secção `access`) e o teste rápido, com o `curl` de token e, se a pessoa lê algum modelo publicado, o `GET` da coleção; nenhum token real aparece. Todas as secções usam o recurso `settings` (só `read` e `update`): a página e o item de nav aparecem com `settings:read`, com os campos travados e sem salvar se faltar `settings:update`, que `PATCH` continua a exigir ([ADR 0007](../architecture/decisions/0007-configuracoes.md)). Configuração não aparece na API: não há endpoint para ler nem editar. Secções futuras (API keys, etc.) entram nesta página. Isto **não** é a conta (`/account`) nem o dashboard do portal. O admin tem `/settings` próprio no `admin.*` (plano de controle); abrir as settings de um tenant a partir do admin fica para depois.

### Admin (`admin.app.com`)

- Slug reservado: o resolvedor **não** trata como tenant. Só URL direta.
- Só membro de grupo **restrito** (`admin?`; seed `admins`). Login neste host; a sessão do apex não entra. Quem não é admin recebe a mesma recusa de credencial inválida. Telas autenticadas exigem `admin?` de novo a cada pedido. Acesso ao host **não** é uma permissão de catálogo.
- Superfícies disponíveis: home, organizações (lista do registry — recurso `organizations`), usuários do portal (`/users`, `platform_users`), grupos (`/groups`, galeria + ficha ao lado `?record=ID`, membros e papéis independentes) e papéis (`/roles`), e-mails enviados pela plataforma (`/emails`, recurso `emails`, só `read`; ver § E-mails enviados), auditoria da plataforma (`/audit`, aba **Auditoria** da área Atividade, recurso `audit`, só `read`; ver § Auditoria) e conta do próprio staff. Organizações: ResourceList de leitura com ResourceToolbar, busca por nome/endereço/dono e filtros de estado, incluindo Em criação (`requested`, `processing`, `canceling`); URLs e filtros de estado antigos continuam aceitos. Ficha lateral em `?record=ID` ou página existente, com plano, dono e datas; dono em chip com link quando há `platform_users:read`; até 20 eventos recentes do plano de controle somente com `audit:read`. Nenhuma criação/edição ou abertura do banco tenant. Editor de plano fica para depois.
- Não gerencia modelos/registros do cliente. Sem módulo `Admin`: é o mesmo `Platform::User` e o overlay de autenticação do plano de controle. Papéis com recursos de staff só em grupos restritos; o grupo aberto `users` não carrega permissões de catálogo (ambiente do portal = ownership).

### Projeto

- Organizations::User com permissão `projects` cria: **nome**; o **`identifier`** é gerado (12 caracteres `[a-z0-9]`), único na organização, imutável. PK numérica como nos outros models. O projeto **pertence à organização**, não a um usuário — sem `created_by`.
- O seed do tenant **sempre** cria um projeto (identifier aleatório, nome = nome de exibição da org). Sempre existe pelo menos um; não se apaga o último.
- Não cria banco novo. Grava no SQLite do tenant.
- Criador que ainda não é tenant owner recebe `manage` em `*` **daquele** projeto (escopo `all`). Quem já está em `owners` já tem acesso total.
- Listar e criar em `/projects`. Ver o registro em `/projects/{id}` (PK). O **identifier** é a raiz do produto (`/{identifier}/…`), não a ficha do projeto. Quem tem permissão pode excluir pela web ou pela API, preservando ao menos um projeto. Arquivamento está no [roadmap](./roadmap.md#v1x-após-a-landing).
- O ambiente trata **um** projeto por vez. Páginas transversais não levam identifier: `/`, `/projects`, `/users`, `/groups`, `/roles`, `/settings`, `/account`, login e senha. O resto (modelagem, registros, e o que a sidebar do produto apontar) vive em `/{project_identifier}/…`.
- Quem pode ver/selecionar um projeto é o **Checker** (`permitted_project_identifiers`). O seletor e `Project.visible_to` só listam esses. Pedido a `/{identifier}/…` sem permissão naquele projeto → 403; modelo inexistente para quem tem acesso → 404.
- Contexto atual (rótulo do seletor em página transversal): cookie host-only `project_identifier` (mesmo critério do `session_token`). Pedido a `/{identifier}/…` atualiza o cookie. Ausente ou inválido → o primeiro projeto permitido (id).
- Seletor na sidebar (casca compartilhada, no v1 só o tenant preenche): no topo da sidebar, `Ui::Menu` de links. Rótulo = nome do projeto atual. A lista mostra os visíveis; escolher um navega para `/{identifier}` (contexto do produto) e grava o cookie. Portal e admin omitem o slot (no `AppShell`, no lugar dele, o kicker mono do host: escudo e "Administração" no admin, "Portal" no portal). Trilho colapsado: só a sigla.

### Modelagem

Quem tem `schema` no projeto (tenant owners têm):

- O catálogo (`/{project}/models`, sidebar Tabelas) é o **diagrama do projeto** (`SchemaCanvas`): um cartão por modelo (auxiliares N:N com selo e borda tracejada) com os campos, e uma linha por relação N:1/1:1 (o N:N desenha-se pelas pontas do auxiliar). Layout calculado no servidor a cada render (um modelo à direita dos que referencia; os sem relação em grade depois), **nada gravado**: arrastar cartões, pan e zoom valem só na tela e **Organizar** volta ao layout. Em janelas estreitas, **Organizar** fica no canto superior esquerdo, **Nova tabela** no superior direito e o zoom no inferior direito. Com mouse, os botões de zoom ficam visíveis. Em telas com toque, a pinça ajusta o zoom e o percentual acompanha o gesto. Os botões também aparecem ao receber foco pelo teclado. Cada cartão é um link para o construtor do modelo; **Nova tabela** (com `schema` `create`) abre o diálogo pelo nome e leva ao construtor (erro: 422 com o diálogo aberto).
- Cria modelo pelo **nome de exibição**. O **identifier** é gerado (slug do nome + sufixo aleatório, p.ex. `anotacao_ab12cd`). Teto de publicados no plano teste; sem teto no padrão.
- Identifier do modelo e de cada atributo: `[a-z][a-z0-9_]*`, 2–64 caracteres. O do modelo é automático e só se edita internamente; o do atributo é a normalização do nome (com `_2` em colisão). Único no projeto (modelo) ou no modelo (atributo). O identifier do modelo entra em `/{project}/{model}` e `/api/projects/{project}/{model}`; o do atributo é a coluna SQLite e a chave JSON. Identifiers reservados do modelo: `models`, `new`, `edit`, `publication`, `attributes`. Do atributo: `id`, `created_at`, `updated_at`, `owned_by_id` — esses campos já existem na tabela física na publicação e **não** se cadastram no catálogo.
- Atributos: nome; tipo; obrigatório; único; **valor padrão** (opcional). Tipos: texto, inteiro, decimal, booleano, data, data/hora, enumeração, arquivo, relação. Enumeração: cada valor tem uma cor de estado do tema (`ghost`, `info`, `success`, `warning`, `error`, `neutral`, `primary`), cada uma com o seu ponto (no construtor, escolhida num seletor só de cores). Depois de aplicar o atributo, os nomes ficam; a cor ainda edita. A API de descoberta continua a listar só os nomes. Modelos Formable (não publicados) declaram o mesmo `kind` e, em enumeração, as cores em `queried_by types:`.
- Relação: aponta para **outro modelo** (não para um registro) e para o tipo. Só se configura no modelo que fica com a FK. v1: **N:1**, **1:1** (N:1 + unique na FK) e **N:N**. Não há “1:N dono da chave” — o inverso aparece na leitura/UI.
- Flag **modelo com dono**: na criação do registro, preenche o Organizations::User dono. Modelos auxiliares N:N herdam a flag do modelo principal. Teto 30 conta modelos `published` + `publishing` **exceto** auxiliares N:N.
- O editor é um **construtor**: campos à esquerda (campos do sistema e chaves de unicidade abaixo), o diagrama do projeto no meio a partir de `xl` (a tabela aberta e o campo aberto marcados; os campos dela abrem no inspetor, outro cartão abre aquela tabela mantendo pan e zoom), inspetor à direita com a ficha da tabela, um campo ou uma chave (`?field=` / `?key=`), e **Dados | Estrutura** no topo para quem tem `schema`. A publicação é **um elemento só** (`PublicationReview`, ver [style.md](../reference/style.md)) no canto superior direito do diagrama (sem ele, da coluna de campos): rascunho, alterações, bloqueios e falha são uma pílula que abre o popover com as operações, e **Publish** mora no rodapé dele; publicando e publicado são só texto, sem botão; erro abre o popover. **Save** fica no rodapé do inspetor e grava só o que ele mostra; **Publish**, no rodapé do popover, aparece quando o rascunho ou atributos/dono/chaves já gravados ainda não foram aplicados, e fica desabilitado enquanto o inspetor tem alteração não salva. Status: `draft` → `publishing` (job) → `published` ou `error`. Só então existem tabela, UI e API de **registros** (CRUD é o checkpoint seguinte; a sidebar Tabelas abre o catálogo, não a lista de registros). A primeira publicação bem-sucedida trava o identifier do modelo e grava `published_at`. Depois dela o modelo está **no ar** (`published_at` presente): um re-publish em curso ou que falhou aparece como `publishing`/`error` no editor, mas tabela, UI e API de registros, a sidebar e a descoberta continuam servindo o esquema anterior (a publicação roda numa transação; a falha desfaz tudo e dá para tentar de novo). O teto de modelos conta esses modelos no ar. Atributos aplicados (`applied_at`) não mudam identifier/tipo. Recusa no publish, não no create.

**Obrigatório depois de publicar.** Dois casos, ambos resolvidos na publicação (uma transação; a contagem refaz-se dentro dela, então um registro vazio gravado entre o clique e o job é apanhado):
- *Atributo existente, opcional → obrigatório:* a pré-checagem conta os registros vazios (`NULL`; texto e enumeração também `''`; boolean só `NULL`, `false` é valor; arquivo sem anexo). Zero ⇒ aplica. Com vazios ⇒ bloqueio com a contagem por atributo (`Código (3)`); o dono resolve completando os registros ou informando no inspetor do campo o **valor de preenchimento** (texto, inteiro, decimal, booleano, data, enumeração), que preenche os vazios e aplica `NOT NULL` na mesma transação e depois é descartado — é do pedido, **não** vira padrão. Relação, arquivo e data/hora não têm preenchimento: só passam com zero vazios. Atributo `unique` com mais de um vazio recusa o preenchimento (um valor constante não é único).
- *Atributo novo obrigatório num modelo já publicado:* tabela **vazia** ⇒ permitido sem padrão; com registros ⇒ exige **valor padrão** (#162) do tipo certo e a coluna nasce `NOT NULL DEFAULT valor`, as linhas existentes ficam com ele. Relação, arquivo, data/hora e `unique` com registros ficam recusados, com a razão no bloqueio.
Antes do Publish o campo segue opcional em formulário e API; depois, 422 se faltar (sem endpoint novo).

**Valor padrão.** Aceitam padrão texto, inteiro, decimal, booleano, data e enumeração (um dos valores); data/hora, arquivo, relação e N:N não, e um atributo `unique` também não. É guardado como texto (`default_value`) e conferido contra o tipo no model. Não é mudança estrutural: vale **na hora** para registros novos, sem Publish e fora das pendências (a aplicação decide, não há `DEFAULT` no banco). O formulário *new* de registros vem pré-preenchido; *edit* e `PATCH` nunca o reaplicam; registros existentes não mudam. Na API, `POST` com a chave **omitida** usa o padrão; chave presente com `null` fica `null` (422 se o atributo for obrigatório). A descoberta continua listando só nomes.

**Guardar valores no histórico.** Caixa no inspetor dos campos texto, inteiro, decimal, booleano, data, data/hora e enumeração, desmarcada por padrão; arquivo, relação e N:N não a têm (salvar com ela ligada a desliga). Marcada, o histórico do registro (§ Auditoria) guarda antes/depois do campo; desmarcada, só que mudou. Como o valor padrão, é metadado: vale **na hora**, sem Publish e fora das pendências, não muda eventos já gravados, a descoberta nem o JSON da API.

**Campo de exibição.** O modelo marca no máximo **um** atributo aplicado de texto, inteiro, enumeração ou data (`display_attribute_id`; quem pode é o tipo, `AttributeKind#display_field?`) que dá nome aos registros: chips e escolhas de relação, listas ligadas, título e trilha da ficha e o ⌘ K. Sem marca vale o primeiro atributo de texto aplicado (ordem do catálogo); valor vazio, ou nenhum texto aplicado, mostra "Modelo 42". Atributo em rascunho não se marca (e aplicado não se apaga). Como o valor padrão, trocar a marca vale **na hora**, sem Publish e fora das pendências. A busca (⌘ K e seletor) segue no id e nos textos; a API e a descoberta não mudam.

**Ordem dos campos.** Arrastar um campo no construtor (ou Alt+↑/↓ na alça) grava a ordem de todos os campos do modelo num pedido só (`PATCH …/attribute_order`, recusa 422 uma lista que não seja cada campo uma vez; precisa de `schema` `update`). Como o campo de exibição, vale **na hora**, sem Publish e fora das pendências: a grade, o formulário de registros e a descoberta da API seguem a ordem nova, e sem campo de exibição marcado o padrão passa a ser o primeiro texto aplicado nela. Campos do sistema e as pontas de um auxiliar N:N não se movem.

N:N gera um **modelo auxiliar** (flag `junction`) na mesma listagem, distinguido como auxiliar; não grava FK em X e Y — os dois apontam para o auxiliar. O auxiliar aceita atributos extra como um modelo normal (ex. horário numa Consulta). Unique no atributo N:N significa **par único** opcional no auxiliar (desligado por omissão, para permitir várias linhas do mesmo par). Sem N:N aninhado no auxiliar. Mesmo em rascunho, um atributo não passa de/para N:N nem troca o alvo de um N:N (`n_to_n_fixed`): apaga e cria outro. A tabela do auxiliar materializa na publicação do modelo que define a relação; depois disso o auxiliar publica mudanças aditivas como um modelo normal.

Regras v1: identifier do modelo imutável após a primeira publicação; identifier único por projeto; publicar só aceita mudanças **não destrutivas** (modelo novo, atributo novo, relação N:1, 1:1 ou N:N nova). Proibido: remover atributo ou modelo, renomear identifier, mudar tipo, tornar obrigatório um campo que ficaria com vazios sem preenchimento, unique em coluna com duplicatas.

**Afrouxar é sempre permitido depois de publicar** (nunca perde dado): obrigatório → opcional, único → não único, 1:1 → N:1 (derruba só o índice único da FK; N:1 → 1:1 é apertar, outra fatia) e **acrescentar valores no fim** de uma enumeração (a cor continua editável). Renomear, remover ou reordenar valores segue recusado (`enum_values: append_only`). Cada afrouxamento de coluna entra na lista de pendências como operação (“Tornar X opcional”, “Remover a unicidade de X”) e **só vale depois de Publish**: até lá o formulário de registros, a API e a descoberta (`GET /api/projects/{id}`) seguem com o contrato aplicado. Seguem travados: extremos de um modelo auxiliar N:N (obrigatórios), o par único de um N:N e apertar o obrigatório (outra fatia). Nenhuma linha de registro é alterada pelo afrouxar.

**Único depois de publicar.** Marcar *Único* num atributo aplicado, ou passar uma relação de N:1 para 1:1 (que cria o índice único da FK), entra na lista como “Tornar X único”. A pré-checagem agrupa os valores repetidos (NULL e `''` não contam) e, havendo, **bloqueia** com o número de grupos, o total de registros afetados e até 10 exemplos (`Código: A (3)`); o dono corrige os registros e publica de novo. Em campo único **vazio é NULL**: o índice do SQLite trata NULLs como distintos mas não `''`, então na publicação os `''` de texto e enumeração viram NULL (mesma transação do índice) e daí em diante o formulário e a API gravam NULL no lugar de `''` nesses atributos (a API já devolvia `null` para texto em branco; só o formulário gravava `''`). Duas gravações concorrentes caem no `RecordNotUnique` já tratado (422 no formulário, 409 na API). Arquivo e N:N não viram únicos (N:N segue com o par único do auxiliar). Antes do Publish a validação e a API seguem como estavam.
**Chaves de unicidade compostas.** Um modelo declara, em “Chaves de unicidade” do construtor (abaixo dos campos), conjuntos de **dois ou mais atributos distintos** que juntos não se repetem. Só entram atributos persistidos na tabela (texto, inteiro, decimal, booleano, data, data/hora, enumeração, relação N:1 e 1:1); arquivo e N:N não, e o mesmo conjunto não se declara duas vezes. Linhas com **algum membro vazio** (`NULL`) não entram na regra, como no índice único do SQLite. A chave nasce em rascunho (edita e apaga à vontade) e o índice único nasce na publicação: na primeira junto com a tabela; num modelo já publicado, depois de conferir que nenhum grupo de linhas a viola — se houver, a publicação **bloqueia** com `duplicate_keys` (contagem de grupos e até 10 exemplos) e o botão Publish fica desabilitado. Aplicada, a chave não muda de atributos: remove-se (pendência “Remover a chave única …” cumprida na próxima publicação, que larga o índice) e cria-se outra. Um atributo usado por uma chave não se apaga até a chave sair. Na gravação, a repetição vira erro `:taken` em `base` ("Já existe um registro com o mesmo Empresa e Código.") — 422 no formulário, **409** na API; a corrida entre a validação e o índice (`RecordNotUnique`) cai no mesmo erro, também para o `unique` simples de uma coluna, nunca em 500.
Publicar é **comparar o desejado com o aplicado** e aplicar a lista de operações que falta (criar a tabela, acrescentar coluna, coluna do dono, tabela de junção, criar ou remover chave única composta; [ADR 0006](../architecture/decisions/0006-publicacao-por-operacoes.md)). Cada atributo guarda o que está aplicado (`applied_shape`); o editor mostra, antes de Publish, **uma linha por operação** pendente. Uma operação que não pode correr (por exemplo, campo obrigatório acrescentado a um modelo já publicado, ou o limite de modelos do plano) **bloqueia**: a lista traz o motivo com a contagem, o botão Publish fica desabilitado e um POST direto responde 422 sem enfileirar. A pré-checagem corre de novo dentro da transação do job; todas as operações e o registro do que ficou aplicado são uma só transação (falha numa desfaz as anteriores) e o modelo publicado segue no ar.

Diagrama: [modelagem.md](../architecture/diagrams/modelagem.md).

### CRUD web

`/{project_identifier}/{model_identifier}` em `{slug}.app.com`

- Lista paginada, new/edit/show, delete. Recorte `own`/`all` quando o modelo tem dono.
- Apagar registro é imediato, sem confirmação, e manda à **lixeira** por 30 dias ([ADR 0010](../architecture/decisions/0010-lixeira-de-registros.md)): o toast traz "Desfazer" (8 s), um `POST /{id}/restore` que pede de novo `delete` com o mesmo `own`/`all` (sem `delete`: 403; fora do recorte ou fora da lixeira: não encontrado). O registro na lixeira some de toda leitura (lista, ficha, `?record=`, edição, escolhas e abas de relação, ⌘ K, download de arquivo) e continua contando na unicidade (criar igual dá `:taken`; restaurar nunca colide). Registro apontado por um visível (N:1/1:1 ou vínculo N:N) não se apaga; restaurar um que aponta para registro na lixeira ou purgado é recusado com a mensagem. Desligar um N:N no seletor continua definitivo.
- Lista (`DataGrid`): busca instantânea (`q`), filtros em chips por enumeração e booleano (`filter[atributo][]=valor`: OU dentro do atributo, E entre atributos; atributo ou valor desconhecido é ignorado), ordenação pelo cabeçalho (`sort`, `dir`: asc → desc → padrão `id` asc), 20 por página.
- Grade por teclado e edição na célula: uma célula no tab order; setas, Home/End e clique a selecionam (o clique não abre o registro). Enter ou duplo clique: na primeira coluna abre o registro; texto, inteiro, decimal e enumeração abrem o editor na célula (Enter salva, Tab/Shift+Tab salvam e andam, Esc cancela, sair da célula salva; valor igual não envia); booleano alterna (também Espaço ou clique no valor); os demais tipos abrem o painel em edição (`&edit=1`), ou em leitura quando a pessoa não edita o registro ou o atributo. Só células de registros em `update` (com o recorte `own`) editam. O valor aparece na hora; `PATCH /{id}` com `surface=cell`, `column` e só `record[{column}]` responde Turbo Stream com a célula: 200 salva, 422 com o editor aberto e a mensagem; coluna que não edita na célula → 422 sem corpo. Falha de rede ou erro do servidor: o valor anterior volta com um toast.
- Ações em lote na grade (quem tem `update` ou `delete` no modelo): uma primeira coluna de caixas (a do cabeçalho marca a página; Shift+clique marca o intervalo; Espaço ou Enter na célula alterna) seleciona linhas da **página atual**; trocar de página ou de consulta limpa, o refresh por morph mantém as que continuam. Com algo marcado, a `BulkBar` flutua embaixo e centralizada na coluna da grade, acima da paginação (desvio deliberado do protótipo, que a punha no canto e cobria as caixas): contagem, "Editar campo" (com `update`), "Apagar" (com `delete`), ✕ e Esc limpam. Editar campo abre um diálogo com os campos que a célula edita (texto, inteiro, decimal, booleano, enumeração) e grava o valor em todos pelo caminho da célula; Apagar é imediato e o toast "Desfazer" restaura todos. Tudo ou nada numa transação: um registro que não valida (o diálogo fica aberto, 422, com o `#id` e a mensagem) ou não se apaga/restaura (toast de alerta) não deixa mudar nenhum. Cada id tem de estar no recorte da ação (`update`; `delete`; para restaurar, `delete` na lixeira), senão nada muda e o alerta diz "não encontrado"; sem a permissão, 403; `ids[]` vazio, acima de 20 ou coluna que não edita na célula: 422. O registro aberto no painel continua aberto, salvo se foi para a lixeira. Sem lote pela `/api`.
- Painel do registro (`RecordPanel`), sem sair da lista: `?record={id}` abre o registro ao lado da grade (abaixo de `lg`, por cima dela), `?record=new` o formulário de criação, `&edit=1` o de edição, `&tab=` uma aba além de Campos (todos os valores): `files` (quando o modelo tem arquivos) ou a chave de cada relação (o identificador do N:N ou do modelo que aponta para cá), uma aba por relação; o resto da consulta (`q`, `filter`, `sort`, `dir`, `page`) continua. O link da primeira coluna e ↑/↓ (com o foco fora da grade) trocam o registro e a URL avança; Esc ou fechar volta à mesma lista. Registro inexistente ou fora do escopo: "não encontrado", sem valor algum. Formulário gerado do catálogo (`RecordForm`) em grupos Campos, Arquivos e Relações; com `surface=panel`, salvar volta à lista com o registro aberto (⌘/Ctrl+Enter com `continue=1`: formulário vazio de novo), erro responde 422 com a lista e a mensagem ao lado do campo, apagar volta à lista (e Desfazer volta com o registro aberto). Relação N:1/1:1 e N:N escolhidas num `Ui::Combobox` que busca no servidor; o N:N envia os ids escolhidos e os mostrados, e só a diferença é ligada ou desligada. A página própria (`/{id}`, `/new`, `/{id}/edit`) usa `RecordPage`: metadados de criação e alteração, campos em duas colunas quando há espaço e abas de relações (`?tab=`) com tabelas somente de leitura e busca. Com `audit:read`, a última aba é **Histórico** (`?tab=history`; § Auditoria, Registros) e o painel ganha, no fim de Campos, o link **Ver histórico** para ela (o painel não lê a trilha); sem a permissão, nem a aba nem o link. Trocar de aba atualiza essa seção e a URL, mantendo a rolagem da ficha. As setas ↑/↓ seguem a ordem e o recorte de leitura de `q`, `filter`, `sort` e `dir`, sem contador. A mesma consulta viaja ao abrir, editar, salvar, descartar ou voltar à lista com o registro aberto no painel. E abre Editar, ⌘/Ctrl+S salva e Esc volta (descarta em edição), respeitando campos e menus. Salvar e Descartar ficam na linha do título; a coluna de apoio aparece a partir de 1280 px.
- Trabalho em equipe na grade, sem indicador "ao vivo": toda gravação de registro de um modelo (criar, editar, célula, apagar para a lixeira, restaurar, purga; pela tela ou pela `/api`) manda um refresh ao stream do Cable daquele modelo no tenant (`{tenant}:records:{id}`, nome assinado), com debounce numa rajada; quem tem a grade aberta a recarrega por morph pelo próprio GET (o `own` vale), mantendo rolagem, consulta e painel, e uma célula ou formulário do painel em edição não é tocado. Quem gravou não recebe o próprio. No topo da casca, à esquerda das ações, `Ui::AvatarStack` (`max: 2`, o resto em "+N", sem hover nem lista) mostra os **outros** com aquela grade aberta que dividem ao menos um grupo com quem vê, cada um uma vez; nada sem ninguém. A presença é uma linha por aba no tenant (`Organizations::Presence`), criada ao assinar `RecordsPresenceChannel` (exige `read` no modelo), renovada a cada 30 s e apagada ao sair; sem sinal há 90 s, não conta. Entrada ou saída só avisa; cada um recarrega a pilha por `GET …/presence`, no próprio recorte. A conexão do Cable num host de tenant identifica a `Organizations::Session` daquele tenant; fora dele, a da plataforma; sessão expirada não conecta, e apagar uma sessão derruba as conexões daquele usuário (as das sessões vivas voltam sozinhas, com o cookie de cada uma).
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
- Recursos **transversais** (`users`, `groups`, `roles`, `projects`, `api`, `emails`, `audit`, `settings`) só com `project: "*"` — não se amarram a um projeto. `api` é o gate JWT/Basic e só tem `read`; o que a API pode fazer nos models segue as mesmas linhas de recurso da UI (`schema` / modelo / `*`).
- Escopo `own` em `users`: usuários que já pertencem a grupos que o ator pode ler (não o tenant inteiro). Em `groups`: só grupos em que o usuário é membro. Em `roles`: só papéis ligados a esses grupos. `all`: qualquer registro. Quem edita membros/papéis de um grupo precisa cobrir (`covered_by?`) todos os papéis daquele grupo — impede auto-escalada entrando num grupo mais poderoso. Não se apaga o último owner nem a própria conta na tela de usuários. A edição do grupo (tenant e admin) é a ficha ao lado da galeria: membros e papéis em `Ui::Combobox` múltiplo (no máximo 20 opções, vazio sem relação) e grava **um** PATCH com o conjunto inteiro de `member_ids[]` **ou** de `role_ids[]` (cada chave vale sozinha). A ficha da pessoa (tenant e admin) diz em frases o que ela pode fazer, por alcance e “via” grupos (só nomeia os grupos que o ator lê; os outros contam como “N outros grupos”), e mostra os grupos que o ator lê. A account do portal e a do admin seguem sem essa lista.
- Recursos de **produto** (`schema`, identifiers publicados) vivem por projeto (ou `project: "*"` para todos). A matriz na UI separa Geral vs um card por projeto.
- UI e API usam o mesmo `Authorization::Checker` (catálogo do Access). Permissões transversais (`users` / `groups` / `roles` / `projects` / `api` / `settings`… em `project: "*"`) **não** contam como acesso a todo identifier de projeto no seletor/`/{identifier}`.

Portal: Platform::User autenticado só vê a org em que é `created_by`. Admin: staff vê todas. Autenticado no tenant sem permissão no projeto → 403. Modelo inexistente para quem tem acesso → 404. Sessão do portal em `{slug}.app.com` → não autenticado. Cookie HTML não autentica `/api`. Platform::User não obtém JWT nem passa em Basic.

### E-mails enviados

Cada envio de `ApplicationMailer` registra **só metadados** (mailer, assunto, destinatário, status `sent`/`failed`, erro truncado com endereços mascarados) na persistência de quem enviou: o plano de controle (sem tenant corrente) ou o SQLite do tenant corrente. **Nunca** corpo, headers, link com token nem código: o link de reset e o código de login são credenciais. Só se acrescenta; não há rota nem método de edição ou exclusão. Decisões: [ADR 0004](../architecture/decisions/0004-registro-de-emails-enviados.md).

- **“Enviado” = o servidor SMTP aceitou a mensagem**, não que chegou; bounce, abertura e clique não existem no v1 e a UI não promete entrega.
- Falha de envio: `failed` com classe e mensagem; a excepção é **relançada** (continua visível no log do job). Falha ao gravar o registro é reportada (`Rails.error`) e não impede o envio nem esconde o erro original.
- O admin lê só os e-mails da plataforma; os de cada tenant só aparecem no `/emails` dele (o staff não abre o SQLite do tenant).
- Telas: aba **E-mails enviados** na área **Atividade** (tenant e admin), somente com `emails:read`; `/emails` preserva a URL. Linha do tempo agrupada por dia, mais recente primeiro (`created_at`, depois `id`), busca em destinatário/assunto/mailer e filtro por resultado. A aba não mostra contador nem sinalização de falhas. O texto abaixo do título explica que Enviado significa aceito pelo SMTP. As duas listas de Atividade têm até 50 itens por página, com contagem e navegação somente no rodapé; cada linha traz um LED de resultado, sem avatar nem texto auxiliar visível. Um clique abre a ficha lateral em `?record=ID`, com os metadados e o erro quando falhou; `/emails/{id}` mostra a mesma ficha em página. Busca, filtros e página são preservados ao abrir/fechar a ficha e voltar. Sem reenvio, exportação nem alertas.
- **Retenção de 90 dias**, um job recorrente por persistência (plano de controle e cada tenant); a falha de um tenant (inclusive ao abri-lo) não para os outros nem o plano de controle.

### Auditoria

Registro de **quem fez o quê, quando e com que resultado**, uma tabela por persistência ([ADR 0005](../architecture/decisions/0005-trilha-de-auditoria.md)). A trilha do **plano de controle** é `Platform::AuditEvent`. Cada tenant tem sua própria `Organizations::AuditEvent` no SQLite.

- **O que grava (plano de controle):** create/update/destroy de usuários do portal, grupos, papéis e organizações (`user.created`, `organization.status_changed`, `organization.plan_changed`…); troca de permissões de um papel, de membros e de papéis de um grupo como **um** evento com `{added, removed}`. Não grava leituras, sessões, e-mails (têm registro próprio) nem o CRUD dinâmico dos modelos publicados.
- **Cada evento:** ação e categoria, resultado (`success`/`failure`/`denied`), origem (`web`/`api`/`job`/`system`), ator e registro auditado (tipo, id e **rótulo copiado do momento**), diff, `request_id`, IP e, nos eventos de organização, o `organization_id`. Quem não é uma pessoa (job, seed) aparece como `system`.
- **O que grava (tenant):** create/update/destroy de usuários, grupos, papéis e projetos, e cada parâmetro de configuração que muda, um evento por chave (`setting.created` na primeira escrita, `setting.updated` depois, diff `value: [antes, depois]`); troca de permissões de um papel, de membros e de papéis de um grupo como **um** evento com `{added, removed}`; o ciclo de publicação de um modelo (`model.publish_requested` com o ator e a origem do pedido; `model.published` e `model.publication_failed` no fim do job, origem `job`, sem ator e com `requested_by` nos detalhes; `model.published` também guarda `operations`, a lista ordenada das operações de esquema aplicadas, cada uma com `type` e só identificadores e nomes da época — nunca o valor de preenchimento nem valor de registro; `model.deleted` ao excluir um rascunho). Rascunho de modelo e de atributo **não** gera evento; os registros dos modelos publicados geram (item abaixo). O provisionamento do tenant deixa os eventos iniciais (`system`). O mesmo `action` por HTML e por API, com `source` distinto.
- **Registros (tenant, [ADR 0005 § Revisão](../architecture/decisions/0005-trilha-de-auditoria.md#revisão-para-a-onda-6--registros-customizados)):** cada registro de modelo publicado não auxiliar criado, alterado, enviado à lixeira ou restaurado, por formulário (página ou painel), célula, lote ou API, grava **um** evento por registro afetado por operação (`record.created`, `record.updated`, `record.discarded`, `record.restored`) na mesma transação da escrita; se qualquer evento falha (inclusive o de uma ponta de vínculo), a escrita (e o lote inteiro) reverte. O lote grava um evento por registro afetado (itens e pontas), todos com o mesmo `request_id`; o registro afetado por vários itens, ou que é item e ponta, junta tudo num evento. Cada evento leva `project_id`, `model_id`, `auditable_id` (o registro), rótulo técnico `"{identifier do modelo} {id}"`, o ator só por tipo e id (sem nome nem e-mail; `system` sem ator), a origem e, em modelo com dono, `metadata.owned_by_id` (o dono depois da escrita). Diff: `{"changed" => [identifiers na ordem do catálogo], "values" => {identifier => [antes, depois]}}`, com `values` só para os campos com **Guardar valores no histórico** (§ Modelagem) e omitido se vazio; anexo trocado entra só pelo identifier, nunca nome, conteúdo ou URL; lixeira e restauração gravam `{"state" => [antes, depois]}` (`active`/`discarded`). **Vínculos** entram em `diff["links"]` dos dois registros participantes, uma entrada por outra ponta e mudança, só com ids: `{"model_id", "attribute"` (o atributo e o modelo que o declara; em N:N, o do lado do registro do evento), `"target_model_id", "target_id", "change"` (`added`, `removed`, `discarded`, `restored`, `updated`), `"owner_id"` (dono da outra ponta no fim da operação, só em modelo com dono) e, só em linha auxiliar com extras, `"changed"`/`"values"`}. Trocar o alvo de N:1/1:1 grava `removed` e `added` na origem e em cada alvo (a FK nunca entra em `changed`); N:N sem extras grava `added`/`removed`; a linha auxiliar com extras, criada, editada, à lixeira, restaurada ou com a ponta trocada, grava nas duas pontas (`added`, `updated`, `discarded`, `restored`; troca = `removed` no par antigo e `added` no novo) e não tem evento próprio. Mudança só de vínculo grava `record.updated` com `changed: []`. A ponta purgada não recebe evento; o N:1 de um registro que vai à lixeira ou volta não gera evento nos alvos. Não geram evento: pedido recusado (403, 404, 422, lixeira recusada por referência, restauração recusada por relação pendente), escrita ou vínculo sem efeito (já existia, alvo invisível ao ator, remoção de inexistente) e a purga da lixeira (inclusive de linha auxiliar). Na leitura, cada entrada de `links` só aparece a quem lê a outra ponta (`read` com `all` no modelo dela, ou só `own` com a ponta ativa, sua e gravada com ele como dono); as demais saem antes de busca, contagem e paginação, o diff ganha `"links_hidden" => true` e `links` sai se nada sobra; `owner_id` só fica para quem lê o modelo da ponta com `all`. Os extras de uma linha auxiliar (`changed`/`values` da entrada) só ficam para quem lê o modelo auxiliar com `all` no projeto dele; sem isso a entrada continua pela regra da outra ponta, mas sem eles, e o diff ganha `"link_extras_hidden" => true`, também antes de busca, contagem e paginação. Retenção de 365 dias, como os demais. **Leitura na página do registro:** a aba Histórico lê só `Organizations::RecordHistory#for_record` (a regra de leitura da revisão: `audit:read` e `read` no modelo; com só `own`, os eventos gravados com o leitor como dono, sem o campo de dono) e só quando é a aba aberta; 25 por página (`history_page`), agrupados por dia, cada um com a frase da ação, o ator pelo **nome atual** (resolvido por `actor_id`, numa consulta por página; id que não existe mais: “Pessoa removida”; sem ator: “Sistema”), a origem e o diff: o rótulo atual do campo (campo removido: o identifier), antes → depois só para valor guardado e “Campo alterado” nos demais, o dono com nomes, o estado na lixeira e na restauração, e uma linha genérica “Vínculos alterados”, sem ids nem extras, para `links`, `links_hidden`, `link_extras_hidden` e outra chave que a tela não conhece. Vazio diz que não há alteração que o leitor possa ver; uma falha da leitura mostra o erro na aba, com o resto da página. Sem `/api` de histórico. Até a leitura por registro (#494), a Atividade **não** mostra esses eventos: ficam fora da lista, da busca, dos filtros, da contagem, de `?record=` e de `/audit/{id}` (404).
- **Autenticação (as duas trilhas):** `session.signed_in` (senha, código ou Google, em `metadata.method`), `session.sign_in_failed`, `session.signed_out`, `session.revoked` (as outras sessões, com a contagem e os ids), `session.google_connected` e `session.google_disconnected` (Conta → Segurança), `account.signed_up`, `password.reset_requested` e `password.reset_completed`, `email.verified`, `token.issued` e `token.failed` (JWT e Basic; só o tenant) e `request.denied` (uma escrita recusada, ou a leitura da própria auditoria; não 404, não validação, não uma lista recusada). Portal e admin gravam na trilha da plataforma; o tenant e a API, na do tenant. São **best-effort**: se o evento não grava, o fluxo segue e o erro é reportado (`Rails.error`, contexto `audit`), sem segredo. Um login falhado com e-mail existente registra a conta; sem conta registra só o **HMAC** do que foi digitado (`metadata.email_hmac`), nunca o texto (pode ser uma senha no campo errado). Nunca entram `session_token`, JWT, `Authorization`, senha nem código, só ids. Falhas repetidas do mesmo IP e alvo na janela de 3 minutos viram poucos eventos (o 1.º, o 2.º, o 4.º, o 8.º… com o total em `metadata.count`). O evento não muda a resposta nem o tempo do fluxo (a redefinição de senha grava um evento para uma conta e para um e-mail sem conta).
- **Só acréscimo:** sem rota nem método de editar ou apagar (`destroy` e `delete` levantam); expira por idade (365 dias), por um job recorrente em cada persistência (§ Jobs). Retenção configurável e apagar a pedido ficam fora.
- **Segredos:** `password_digest`, token, `authorization` e afins aparecem como `[FILTERED]`; o e-mail não (é a identidade auditada).
- **Falha de gravação:** numa mudança de dado, a mudança **reverte** junto (mesma transação); um evento de autenticação, quando existir, é best-effort e nunca bloqueia o fluxo.
- **Tela (admin):** `/audit`, permissão `audit` (só `read`; o grupo `admins` a recebe por migration), aba **Auditoria** da área **Atividade**, em linha do tempo por dia, mais recente primeiro (`created_at`, depois `id`), com frases localizadas, busca em ação, ator, registro e resultado e filtros combináveis de categoria e resultado. Um clique abre a ficha lateral em `?record=ID`; `/audit/{id}` mostra a mesma ficha em página. Busca, filtros e página são preservados ao abrir/fechar a ficha e voltar. A ficha mostra os campos, metadados gravados e diff de atributos (antes/depois) ou conjuntos (adicionados/removidos); rótulos são os históricos. Num `model.published` com `operations`, a seção **Operações aplicadas** (entre o diff e os detalhes adicionais) lista uma frase no passado por operação, na ordem gravada (lista vazia: frase de que nada mudou; tipo desconhecido: texto genérico); evento antigo vem sem a seção. Quem só tem uma das permissões entra na aba permitida; abas não consultam nem expõem o recurso sem permissão. O admin **não** vê eventos de dentro de um tenant. A ficha de uma organização (`/organizations/{id}`) mostra um card **Audit** com os **20** últimos eventos daquela organização (data, ação, ator, resultado; cada um abre `/audit/{id}`), só para quem tem `audit:read` além de `organizations`; sem a permissão a ficha vem sem o card e sem a consulta.

### Credencial (senha e e-mail verificado)

`password_digest` **pode ser nulo**; `email_verified_at` nulo = não verificado (linhas existentes seguem com senha e não verificadas). Modelo e porquê: [ADR 0002](../architecture/decisions/0002-credenciais-e-metodos-de-login.md).

- Conta **sem senha** é válida. Staff continua a exigir senha; o cadastro público do portal exige senha; o do tenant só com a senha ligada. Com `password` presente valem confirmação e o limite de 72 bytes.
- Todo `authenticate_by` com digest nulo devolve `nil` **com custo de bcrypt igualado**: nenhuma resposta mais rápida revela conta sem senha. Login HTML, `POST /api/tokens`, Basic em `/api` e no download de anexo respondem como credencial inválida.
- Account (`SettingsLayout`; secções por host: tenant Perfil, Grupos, Preferências, Segurança, Sessões; portal sem Grupos; admin só Perfil, Preferências e Segurança; cada secção salva sozinha). **Preferências** salvam ao escolher: aparência, idioma e densidade da grade (`grid_density`: `compact`, `standard` por omissão, `comfortable`; 32, 36 ou 44 px por linha na grade de registros de quem vê; fora da lista = 422; a API não a expõe).
- Account → Segurança (portal e tenant) por estado: **com senha** ⇒ trocar (nova + confirmação + **senha actual**, sempre); **sem senha** ⇒ “Definir senha” (sem senha actual), que exige **autenticação recente**, senão vai à reautenticação. Definir mantém a Session actual e revoga as outras. O staff (`admin.*`) mantém o Account de hoje (só trocar). `PATCH /api/account` não define a primeira senha (quem chega à API já tem senha). Quem tem `users` define a senha pela ficha em `/users` (tenant e admin); isso revoga as Sessions HTML desse usuário.
- Reset de senha (`/password`, portal e tenant) serve a “esqueci” e a “definir”; a resposta é neutra (não revela se o e-mail existe); concluir verifica o e-mail e revoga todas as Sessions.
- Provas de posse do e-mail: o código de e-mail, o `email_verified` do Google ou a conclusão de um reset. Verificar quem já está verificado é no-op.

### Código por e-mail e verificação

Código de uso único para `verify_email` e `reauthenticate` (Account), `sign_in` (portal e tenant) e `sign_up` (portal e tenant). Formato, limites, tabelas e porquê: [ADR 0001](../architecture/decisions/0001-codigo-por-email.md); **não é MFA**.

- Código de outro usuário, finalidade ou tenant, expirado ou já consumido nunca valida; tentativas são limitadas e atómicas. Só vale se o e-mail da conta não mudou desde o pedido.
- O e-mail (`en` e `pt-BR`) leva o código **só no corpo**, nunca no assunto e sem link; informa a validade. O código **nunca é argumento de job** nem vai para o log.
- Pedidos e verificações têm limite por e-mail e por IP; excedido: toast `rate_limited` (429 em Turbo Stream) e nada é enviado.
- Account → Segurança (portal e tenant; **não** staff): o e-mail aparece só leitura com o estado verificado/não. Não verificado: **Enviar código** (`POST …/account/email_code`) e campo para digitá-lo (`PATCH …/account/email_code`); sucesso grava `email_verified_at`. Sem `ApplicationMailer.configured?` fica só a leitura e os endpoints respondem 404.
- **Login por código** (`/login/code`, portal e tenant; nunca `admin.*`): sem `ApplicationMailer.configured?` o link continua visível e `/login/code/new` responde 200 com “indisponível no momento” (os demais endpoints do código respondem 404). Pedir aceita **qualquer** e-mail e responde **igual** (mesmo redirect, status e corpo); o código só é enviado se a conta existe. Só vale no navegador que o pediu (cookie assinado, host-only): outro navegador, outro host ou cookie ausente falha como código errado. Código certo ⇒ e-mail verificado (a senha, se houver, fica) ⇒ `start_new_session_for`, sem revogar outras Sessions. Staff entra no portal como qualquer `Platform::User`; `/api` ignora o código.
- **Cadastro com código** (`/signup/code`, portal e tenant): `GET` tela, `POST` reenvia, `PATCH` confere e cria a conta; mesmo vínculo e limites. Sem pedido no navegador volta ao `/signup`; sem conta pendente (e-mail já em uso) o reenvio responde igual e não envia nada. No tenant o pedido pendente fica em `organizations_email_codes` sem usuário (`user_id` nulo só na finalidade `sign_up`).

### Google (portal)

Entrar com o Google (OpenID Connect) **só no apex**: em `admin.*` e `{slug}` os caminhos `/auth/…` respondem 404 e o login do staff não tem o botão. O [ADR 0003](../architecture/decisions/0003-google-no-portal.md) define o fluxo vigente. O login do tenant tem o próprio botão e passa por este callback, como descreve a seção abaixo ([ADR 0011](../architecture/decisions/0011-google-no-tenant.md)).

- **Disponibilidade:** credentials `google.client_id` e `google.client_secret` (ver [infra.md](../guides/infra.md)). Sem elas não há botão, card nem rotas (404).
- **Início:** `POST /auth/google_oauth2` com o token CSRF do Rails (GET responde 404). Qualquer falha do fluxo: redirect ao login com **uma** mensagem genérica.
- **Callback sem sessão** (identidade pelo `sub`, nunca pelo e-mail): (1) identidade existente ⇒ entra como o usuário dela; (2) sem identidade nem conta com o e-mail, e `email_verified` ⇒ cria o `Platform::User` (verificado, **sem senha**, grupo padrão) e entra; (3) conta local com e-mail **verificado** e `email_verified` ⇒ vincula, entra e avisa por e-mail; (4) conta não verificada, ou `email_verified` falso **ou ausente** ⇒ recusa e pede para entrar por outro método e conectar o Google em Account.
- **Account → Segurança, linha Google** (portal): **conectar** (`POST /auth/google_oauth2` com a Session logada) e **desconectar** (`DELETE /dashboard/account/identities/:id`) exigem autenticação recente e revogam as outras Sessions. Um `sub` já ligado a outra conta é recusado. Só se desconecta se sobrar outro método de entrada (senha, ou e-mail verificado com e-mail configurado). Sucesso grava `session.google_connected` ou `session.google_disconnected` e, se alguma Session acabou, `session.revoked`, na trilha da plataforma.

### Google (tenant)

Entrar no tenant com Google usa a identidade e as permissões **daquele tenant** ([ADR 0011](../architecture/decisions/0011-google-no-tenant.md)). Conectar e desconectar ficam em Conta → Segurança.

- **Opção e botão:** `authentication.google_enabled` em `Organizations::Setting`, padrão `false` sem linha salva. O botão "Continuar com Google" do login do tenant só aparece, e `POST /login/google` só inicia, com credenciais do ambiente e a opção ligada (senão 404). O consumo revalida as duas: desligar entre o início e o consumo impede a sessão.
- **Identidade:** `Organizations::Identity` no SQLite do tenant (provedor + `sub` → `Organizations::User`), único por provedor e `sub` e por usuário e provedor. O mesmo `sub` em outro tenant ou no portal não concede acesso aqui. O login resolve primeiro pelo `sub`; mudar ou perder o e-mail no Google não transfere o vínculo.
- **Primeiro vínculo:** automático só se o e-mail normalizado do ID token é o de uma conta local **verificada** e `email_verified` é o booleano `true` (ausente, falso ou outro tipo não vincula). Sem conta correspondente, volta ao login com a mensagem genérica e **nada** é criado (usuário, identidade ou `members`): o login pelo Google nunca cadastra. O vínculo só se efetiva se a sessão abrir (mesma transação); `sub` de outra conta ou segundo `sub` da mesma conta não substitui vínculo.
- **Fluxo:** `POST /login/google` (CSRF) cria uma intenção cifrada e assinada, sem registro (`Authentication::Handoff.issue_intent`: slug, finalidade `sign_in`, challenge de um verificador guardado no cookie host-only `google_verifier`, 10 minutos) e segue ao apex em `GET /auth/google_oauth2/entry?intent=…`, página que repassa a intenção ao `POST /auth/google_oauth2?intent=…` (CSRF do Rails). O client é o mesmo do portal, com callback fixo no apex, `state` e PKCE `S256`; o callback valida a intenção e, com ela, só o fluxo do tenant segue: intenção adulterada, vencida ou de outra finalidade nunca cai no fluxo do portal, e a sessão do portal não escolhe usuário nem finalidade. O apex devolve ao tenant uma passagem cifrada de 30 segundos (`GET /login/google/consume?token=…`) com origem `google` e finalidade presa ao tenant; o tenant valida origem, slug, prazo e verificador, consome o `jti` (a mesma tabela da passagem do dashboard), descarta o verificador e só então resolve o usuário. Passagem válida é gasta mesmo se a resolução falhar; a do dashboard não serve aqui e vice-versa.
- **Cadastro pelo Google** (`POST /signup/google`, retorno em `GET /signup/google/consume`): só com o cadastro ligado, o Google ligado e credenciais (senão 404 nas duas, sem gastar a prova). Finalidade `sign_up` própria, com o cookie `google_sign_up_verifier`: a prova não abre login nem conexão, e as delas não cadastram. Exige `email_verified` booleano `true`; cria a conta verificada, **sem senha**, em `members`, liga o `sub` e abre a Session na mesma transação. `sub` já ligado, e-mail já em uso ou não verificado recebem a **mesma** recusa genérica no `/signup` e nada é criado; grava `session.google_sign_up_rejected` com o motivo interno. Teto do plano atingido também recusa.
- **Conta → Segurança, linha Google:** **conectar** (`POST /account/google`, retorno em `GET /account/google/consume`) exige credenciais, a opção ligada e autenticação recente; a intenção é presa à Session e ao usuário que pediu, e a prova de volta (finalidade própria: não abre login, e a de login não conecta) só vincula o `sub` à mesma Session viva e recente do mesmo usuário, mesmo que o e-mail do Google seja outro, ausente ou não verificado; o vínculo não altera nem verifica o e-mail local. **Desconectar** (`DELETE /account/identities/:id`) exige autenticação recente e funciona com o Google desligado ou sem credenciais; só se sobrar, entre os métodos ligados, senha ou e-mail verificado com e-mail configurado (quem se cadastrou pelo Google e não tem senha nem código ligado não desconecta). Os dois revogam as outras Sessions do usuário e mantêm a atual; conectar avisa por `IdentityMailer.connected` (com e-mail configurado). Sucesso grava `session.google_connected` ou `session.google_disconnected` e, se alguma Session acabou, `session.revoked` (como em Sessões); recusas gravam `session.google_connect_rejected` e voltam a Segurança com mensagem genérica.
- **Sessão:** pelo caminho comum (`start_new_session_for`, `metadata.method: google`, auditada), **sem** crédito de autenticação recente: ação sensível logo depois pede senha ou código. Recusas gravam `session.google_rejected` com o motivo interno; o navegador vê só a falha genérica do login. Provas, códigos OAuth, `state`, verificadores e tokens saem dos logs; as respostas do fluxo levam `no-store` e `no-referrer`, menos a página `entry` do apex, que leva `same-origin` ([ADR 0011](../architecture/decisions/0011-google-no-tenant.md)); nenhum token do Google é guardado.
- **/settings:** a secção **Autenticação** mostra o Google com `settings:read` e grava com `settings:update` (403 sem ele), com a auditoria por chave de sempre. Sem credenciais a opção aparece desabilitada com a explicação, sem expor segredos.

### Sessão HTML

**Abrir ambiente pelo dashboard.** O criador com e-mail verificado usa a sessão do portal para abrir em nova aba a conta verificada com o mesmo e-mail no tenant, com os acessos que ela já tem. O clique envia um POST protegido por CSRF, que cria uma intenção de 10 minutos vinculada à sessão do portal e ao slug. O tenant vincula à intenção o challenge do cookie temporário do navegador. O portal só emite após validar e consumir a intenção no retorno. O token final vale 30 segundos e pode ser consumido uma vez pelo navegador no slug. A sessão criada no tenant é independente e nasce sem crédito de autenticação recente. O login normal continua disponível para acesso direto ao endereço e para falhas da passagem. Início, emissão e consumo têm limite de 10 pedidos por IP em 3 minutos cada. Redirecionamentos entre hosts usam HTTPS na porta 443 fora do ambiente local. Em local, preservam esquema e porta. [ADR 0008](../architecture/decisions/0008-passagem-assinada-entre-hosts.md).

Cookie host-only `session_token` (permanente no cliente; a política vive no servidor). Nas três superfícies (portal, staff, tenant), com a Session daquela identidade:

- No tenant, o cookie e o link de reset de senha valem só no tenant que os emitiu (ids recomeçam em cada banco), como o JWT. Nas três superfícies o link de reset vale uma vez.
- TTL absoluto **14 dias** desde `created_at`; idle **7 dias** desde a última actividade na Session.
- Pedido com sessão expirada: apaga o cookie, destrói a linha, trata como não autenticado (redirect ao login da superfície).
- Troca de senha na conta (autenticado): mantém a Session actual e revoga as outras daquela identidade.
- Todo login HTML (senha, código, Google, cadastro confirmado) cria a Session só por `start_new_session_for`; entrar com código não revoga outras Sessions.
- Login com senha inválida (e-mail inexistente, senha errada, conta sem senha e, no admin, conta que não é staff): mesmo redirect ao login e a mesma mensagem no cartão ("E-mail ou senha incorretos."); nada distingue os casos.
- Reset de senha, `StaffCredentials.sync!` quando o digest muda, ou senha definida por outrem: revoga **todas** as Sessions HTML desse utilizador.
- Logout destrói só a Session do cookie actual.
- **Sessões activas** (secção de Account no portal e no tenant; staff não tem): lista as Sessions vivas do próprio usuário (navegador/sistema, IP, última actividade; o header cru nunca aparece) e marca a actual. Revogar uma (`DELETE …/account/sessions/:id`) invalida o cookie dela; revogar a actual equivale a sair. “Sair de todos os outros” (`DELETE …/account/other_sessions`) exige autenticação recente. Id de outro usuário, de outro ambiente ou de Session expirada: 404.
- **Autenticação recente:** “recente” = até **10 minutos** desde o login ou da última reautenticação da Session. Ação sensível sem senha actual a confirmar (definir a primeira senha, conectar/desconectar Google, sair de todos os outros) redireciona à reautenticação quando vencida.
- **Reautenticação** (portal `/dashboard/account/reauthentication/new`, tenant `/account/reauthentication/new`): por **senha** (se a conta tiver) ou **código por e-mail** (se `ApplicationMailer.configured?`; não é MFA). O Google **não** é método de reautenticação. Sem nenhum método a tela diz isso. Sucesso volta ao `return_to`, aceito só se for path interno (sem host, esquema nem `//`); senão vai para Account. `?reason=` diz a ação que pediu a confirmação, de uma lista fechada (`other_sessions`, `set_password`, `connect_google`, `disconnect_google`): a tela nomeia a ação pelo i18n e nunca ecoa o valor recebido; fora da lista ou ausente, texto genérico. `?via=` (`password` / `code`) escolhe o método na tela, e `sent=1` volta com o campo do código depois do envio. Senha ou código errado volta à mesma tela, no mesmo método, com o erro no cartão. Staff não tem esta página.

JWT/API: inalterado (Basic cai na hora ao trocar senha; Bearer até `exp`).

### Transversal

- Paleta de comandos (`⌘ K` / `Ctrl+K`, nos três hosts com a casca nova): "Ir para" repete a sidebar (itens que o usuário vê, as telas de área com a área como dica e, no tenant, os outros projetos) e leva à Conta, que a sidebar deixa ao menu do perfil; admin e portal não têm "Registros" nem troca de projeto. "Registros" (tenant) busca no servidor (≥ 2 caracteres, só tabelas publicadas com `read` e recorte `own`, 5 por tabela e 12 no total, `#id · primeiro texto pesquisável`); "Ações" (com o ícone num quadrado de contorno) são os elementos da tela com `data-command="Rótulo"` (opcionais `data-command-keywords`, `data-command-shortcut` e `data-command-icon`, o ícone como marcação SVG; helper `command_attributes(label, keywords:, shortcut:, icon:)` com o nome de qualquer ícone do conjunto), lidos do DOM a cada abertura e ativados por `click()`, então herdam a autorização da tela. Tela nova ganha ações marcando o elemento, sem mexer na paleta.
- Proibido (403) e não encontrado (404, `RecordNotFound` num controller HTML) para quem está autenticado no tenant, admin ou portal: página dentro da casca do host, com `h1`, explicação e "Voltar ao início" (home do host). O 403 do tenant nomeia o ambiente e oferece “Ver seus grupos” na conta. O 404 mostra o atalho ⌘K para a paleta. Pedidos não HTML preservam as respostas atuais. Fora da casca, o 404 padrão continua estático. Em endereço de tenant sem organização pronta, GET HTML mostra um 404 sem casca com link para o portal. O mesmo endereço recebe o mesmo corpo se o ambiente não existir ou ainda não estiver pronto. A página só exibe o host se ele tiver formato de slug.
- Mutação HTML bem-sucedida (create/update/destroy de listagens Formable, publish de modelo, pedir/cancelar ambiente no portal) mostra toast de sucesso; falha continua em toast/alert ou erros no form/modal. Sem toast de sucesso em login/logout.
- Query de negócio de um tenant nunca lê o SQLite de outro.
- Sem contexto de tenant, não há query tenantada.
- Projetos no mesmo tenant isolam-se por identifier / prefixo de tabela / RBAC.
- Toda ação em recurso de projeto é autorizada no servidor.
- Logs sem senha, token JWT nem header `Authorization`. Linhas de request levam `request_id`, superfície, tenant e (depois de autenticado) o id do ator, nunca e-mail; falhas de `Rails.error.report` viram uma linha estruturada.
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
| `/signup/code`, `/login/code` | código por e-mail (cadastro e login); sem e-mail configurado, só `/signup` e `/login/code/new` respondem 200 “indisponível”, o resto 404 |
| `/auth/google_oauth2` (`POST`), `/auth/google_oauth2/callback`, `/auth/failure` | Google no portal e, com `intent`, retorno do login Google do tenant; só com credentials, 404 sem elas |
| `/auth/google_oauth2/entry` | etapa do apex do Google do tenant: repassa a intenção ao `POST /auth/google_oauth2` |
| `/password` | reset de senha do **portal** |
| `/dashboard` | assistente de configuração (Plano → Ambiente → Criação → Pronto); `?step=environment` abre o passo do ambiente |
| `/handoff/start/:slug` (`POST`) | clique de “Abrir ambiente” com CSRF, que cria a intenção e redireciona ao tenant em nova aba |
| `/handoff/issue` (`GET`) | retorno do tenant com `slug`, `intent_token` e `challenge`; exige a intenção válida vinculada à mesma sessão do criador verificado e ao ambiente pronto. Sessão ausente leva ao login e depois ao dashboard |
| `/dashboard/organization` | `GET`: ficha do ambiente só em `success` (senão volta a `/dashboard`); `POST` cria, `cancel` cancela |
| `/dashboard/plan` | tabela única de comparação: teste (default, tetos) e padrão (sem tetos de contagem); três estados (no Teste, sem ambiente, no Padrão); solicitar padrão desabilitado |
| `/dashboard/account` | nome, sobrenome, e-mail (só leitura; verificar), senha (trocar ou definir), contas conectadas, sessões activas, locale, aparência |
| `/dashboard/account/identities/:id` (`DELETE`) | desconectar uma conta conectada (Google) |
| `/dashboard/account/reauthentication/new` | confirmar a identidade (senha ou código) para ação sensível; `?return_to=` interno, `?reason=` de lista fechada |

Sem `/projects`, sem `/api`. Sem link para `admin`.

### Admin — `admin.app.com`

| Caminho | Uso |
| --- | --- |
| `/` | Saudação pela hora da aplicação. Mostra ambientes com erro e na fila ou em criação (com `organizations:read`, links para as respectivas abas de Organizações), e-mails com falha nas últimas 24 h (com `emails:read`, link para E-mails filtrados por falha) e cadastros dos últimos 7 dias (com `platform_users:read`, link para Pessoas). |
| `/login` | sessão staff (mesmo `Platform::User`) |
| `/account` | conta do staff |
| `/settings` | parametrizações do plano de controle (flags; secções futuras) |
| `/organizations` | todas as orgs, busca e filtros de estado; metadados (nome, slug, status, plano, criador) |
| `/organizations/{id}` | detalhe; ganchos de plano/pagamento |
| `/users` | Platform::User (Pessoas e acesso: lista, ficha ao lado `?record=ID`, diálogo de adicionar só com senha; e-mail só na criação; senha em branco na edição mantém a atual) |
| `/groups` | grupos do plano de controle (Pessoas e acesso: galeria, ficha ao lado `?record=ID`, membros e papéis independentes) |
| `/roles` | papéis e permissões do plano de controle (catálogo fechado; sem project/scope) |
| `/emails` | e-mails enviados pela plataforma (somente leitura; `/emails/{id}` traz o erro quando `failed`) |
| `/audit` | auditoria da plataforma (aba Auditoria da área Atividade do admin) (somente leitura, recurso `audit`; `/audit/{id}` traz o diff; ver § Auditoria) |

### Tenant — `{slug}.app.com`

| Caminho | Uso |
| --- | --- |
| `/login`, `/login/code` | sessão Organizations::User (só os métodos ligados em Settings) |
| `/signup`, `/signup/code` | cadastro Organizations::User por e-mail (com o cadastro ligado; senão 404) |
| `/signup/google` (`POST`), `/signup/google/consume` | cadastro pelo Google: início e consumo da passagem do apex |
| `/handoff/new` (`GET`) | vincula uma prova de partida válida ao challenge do navegador no slug e volta ao portal. Prova ausente, expirada ou usada recebe 404 |
| `/handoff/consume` (`GET`) | aceita o token uma vez no slug. Falhas de validação levam ao login com a mensagem genérica |
| `/password` | reset de senha do **tenant** |
| `/account` | nome, sobrenome, e-mail (só leitura; verificar), senha (trocar ou definir), sessões activas, locale, aparência |
| `/account/reauthentication/new` | confirmar a identidade (senha ou código) para ação sensível; `?return_to=` interno, `?reason=` de lista fechada |
| `/` | Abre o projeto atual quando há um acessível. Sem projeto, mostra saudação, atalho para Projetos com `projects:read` e atalhos recentes permitidos. |
| `/projects` | lista de projetos do tenant (criar; teto 5 no plano teste) |
| `/users` | Organizations::User (Pessoas e acesso: lista, ficha ao lado `?record=ID`, diálogo de adicionar com código por e-mail ou senha; e-mail só leitura na edição; teto 15 no plano teste, “Adicionar pessoa” desligado com o motivo) |
| `/groups` | grupos do tenant (Pessoas e acesso: galeria, ficha ao lado `?record=ID`, membros e papéis independentes; `scope: :own`) |
| `/roles` | papéis e permissões do tenant (RBAC) |
| `/emails` | e-mails enviados por este tenant (somente leitura; `/emails/{id}` traz o erro quando `failed`) |
| `/palette/records?project={identifier}&q=` | registros do projeto para a paleta ⌘ K (HTML parcial; ver § Transversal) |
| `/audit` | auditoria deste tenant (somente leitura, recurso `audit`; `/audit/{id}` traz o diff e os detalhes; ver § Auditoria) |
| `/settings` | parametrizações do produto (JWT/Basic, métodos de entrada e cadastro; secções futuras) |
| `/login/google` (`POST`), `/login/google/consume` | Google no tenant: início e consumo da passagem do apex; só com credentials e a opção ligada |
| `/{identifier}` | Início do projeto com tabelas publicadas que a pessoa pode ler, atalho para gerenciar tabelas e contagem de rascunhos com leitura de estrutura, e atalhos recentes permitidos. |
| `/{identifier}/models` | modelagem |
| `/{identifier}/models/{id}` | construtor do modelo; `?field={id}` / `?field=new` e `?key={id}` / `?key=new` abrem o inspetor (§ Modelagem) |
| `/{identifier}/{model}` | lista de registros; `?record={id}` / `?record=new` abre o painel do registro (§ CRUD web) |
| `/{identifier}/{model}/new` | criar |
| `/{identifier}/{model}/{id}` | ver |
| `/{identifier}/{model}/{id}/edit` | editar |
| `POST /{identifier}/{model}/{id}/restore` | Desfazer o delete: tira o registro da lixeira (§ CRUD web) |
| `PATCH` / `DELETE /{identifier}/{model}/bulk` | lote: editar um campo / mandar à lixeira os `ids[]` selecionados (§ CRUD web) |
| `POST /{identifier}/{model}/bulk/restore` | Desfazer o apagar em lote (§ CRUD web) |

### API (só no host do tenant)

| Caminho | Uso |
| --- | --- |
| `/api/tokens` | emitir JWT (e-mail/senha do Organizations::User) |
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
| DELETE | `/{id}` | excluir: `204`, manda à lixeira (some do `GET` e das relações; 30 dias até a purga; sem restauração pela API) |

`{id}` do registro pode ser o id interno do item; o que não é numérico de banco na URL é o **projeto** (e o modelo).

### Autenticação (por tenant)

Credenciais = Organizations::User (e-mail/senha) e, no Basic, o mesmo par. Conta sem senha nunca autentica (401 igual a credencial inválida). `Platform::User` e cookie HTML não valem. Cookie em `/api` não cria sessão; `Authorization` Bearer **ou** Basic (os dois no mesmo pedido → 400). Padrão: **os dois esquemas ligados** (`Organizations::Setting`, padrão no código; o tenant nasce sem linhas). Esquema desligado → 401 sem `authenticate_by` / sem verificar JWT. Flags no tenant, não no projeto.

| Esquema | Header / fluxo |
| --- | --- |
| JWT | `POST /api/tokens` com e-mail e senha → `Authorization: Bearer <jwt>` |
| HTTP Basic | `Authorization: Basic` + `base64(email:password)` em cada request; split no primeiro `:` |

`POST /api/tokens` **sempre 401** se não emitir (esquema off, senha errada, user inexistente, sem `api:read`). Sem oráculo 403. Recurso: credencial aceita **depois** `allow?(:api, :read, project: "*")` — falta `api` → **403**.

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
- Item e tokens: `{ "data": { … } }`. Tokens (entrada sem `data`): `{ email, password }` → `{ token, token_type, expires_in }` (200). Erro: `{ "error": { "status", "code", "messages", "fields?" } }`. `code` estável em inglês (`unauthorized`, `forbidden`, `validation`, `rate_limited`, `payload_too_large`, `unsupported_media_type`, `unavailable`, …).

| Código | Quando |
| --- | --- |
| 200 | leitura/lista/patch **e** tokens |
| 201 | criação |
| 204 | delete |
| 400 | Bearer e Basic no mesmo pedido |
| 401 | sem credencial, inválida, JWT expirado, esquema desligado, tokens sem `api`, cookie só |
| 403 | Bearer/Basic **aceitos** sem `api` ou sem o recurso |
| 404 | modelo ou registro inexistente neste projeto (ou fora do escopo `own`) |
| 409 | unique (`:taken`, inclusive chave composta em `fields.base`) ou FK restrita (`:restrict_dependent`) |
| 413 | `Content-Length` > 8 MB |
| 415 | escrita que não é JSON |
| 422 | validação |
| 429 | rate limit |
| 503 | SQLite busy |

A documentação pública e o OpenAPI por projeto estão no [roadmap](./roadmap.md#revisão-da-plataforma).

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

Evolução v1: só operações não destrutivas (modelo novo, atributo novo — obrigatório só nas condições de § Modelagem —, relação N:1, 1:1 ou N:N nova). Publicar o resto deve ser rejeitado. Dois projetos no mesmo tenant não compartilham o mesmo nome físico de tabela.

Registro de modelo com dono: coluna/associação de plataforma para o Organizations::User dono, não um atributo editável do catálogo.

## Jobs

Solid Queue (e Solid Cache / Cable) no SQLite da app. Em produção inicial, `SOLID_QUEUE_IN_PUMA=true`. Redis/Sidekiq só se aparecer requisito que o Solid não cubra — aí é decisão nova em [../architecture/overview.md](../architecture/overview.md).

Jobs para trabalho lento: provisionar SQLite do tenant, publicar schema, processar uploads. Recorrente (`config/recurring.yml`): purge dos registros de e-mail com mais de 90 dias e da **auditoria** com mais de 365 dias (`Platform::PurgeAuditEventsJob` e `Organizations::PurgeAuditEventsJob`, um por persistência, em horas próprias para não competir com os de e-mail pelo escritor único do SQLite; o IP sai com o evento). A **lixeira de registros** se purga todo dia às 6h (`Organizations::PurgeDiscardedRecordsJob`): apaga em definitivo o que está lá há mais de 30 dias, quem aponta antes do alvo, e só então solta os anexos. Nenhum job percorre tenants: para e-mail, auditoria e lixeira, a entrada recorrente enfileira um job (`Organizations::PurgeMailDeliveriesJob`, `Organizations::PurgeAuditEventsJob`) dentro de cada tenant (`with_each_tenant`), o gem o serializa com o tenant e o executa dentro dele; cada purge corre, repete e falha sozinho, e um tenant que não abre ou falha não para os outros. A mesma fila por tenant remove passagens expiradas às 6h30, fora do pedido de login. Job de provisionamento corre o lock e a finalização (`processing` → `success` / `canceled` / `error`); o model só responde status e updates simples. **Não** logar `password_digest`. Se a org estiver `canceling`, o job grava `canceled` e para. Falha marca `error`. Nova tentativa 1 hora depois de `error` ou `canceled`. **Fases** (`Platform::Organization::PROVISIONING_PHASES`: `queued`, `received`, `database`, `structure`, `project`, `ready`): o job grava cada uma a partir de `database` (`provisioning_phase`) num commit antes do trabalho dela; em `requested`/`canceling`/`canceled` a fase é `queued`, em `processing` sem passo gravado é `received`, em `success` é `ready`, em `error` fica onde parou; gravar a fase não gera evento de auditoria. **Ao vivo:** todo commit que muda status, fase ou espera da nova tentativa transmite um refresh sem payload no stream `[organization, :provisioning]`, que só o usuário da plataforma que criou a organização assina (`OrganizationProvisioningChannel`); ao fim da espera, `Platform::ReleaseRetryJob` transmite de novo para a tela liberar a nova tentativa.

## Testes

Como escrever e organizar: [../reference/testing.md](../reference/testing.md). CI: `bin/rails test` e `bin/rails test:system`.

Casos negativos obrigatórios: permissão negada, tenant errado, JSON 422, cookie do portal no host do tenant, código de e-mail de outro usuário/tenant/expirado/consumido, conta sem senha na API (401 igual), e-mail alterado (422), Google com `email_verified` ausente/falso ou `sub` de outra conta, cadastro no portal e no tenant com e-mail em uso (sem enumeração), owner sem método de entrada (422), corpo/link/código no registro de e-mails, slug reservado (`admin`, `dashboard`), staff sem tenanted, JWT expirado / tenant errado, Basic inválido, esquema de API desligado no tenant, sem permissão `api`, Platform::User na API = 401, cookie HTML em `/api`, segundo ambiente no mesmo Platform::User, job vazando tenant, publicação destrutiva, recorte `own` furado.

System test só nos fluxos da banca (cadastrar → dashboard → criar ambiente → projeto → publicar modelo → CRUD de registro), não em cada flash. A API genérica tem testes de integração por verbo HTTP e código de status.

