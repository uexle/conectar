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

**Próximo:** onda 5 da [revisão da plataforma](#revisão-da-plataforma), API e saída de dados, com arquivamento de projeto (12). Convite (10) e configurações do admin (11) entram na onda 6.

### Fila restante (v1)

Mesmo padrão. Só o que [behavior.md](./behavior.md) já pede ou a casca já exige; sem inventar stack. PR própria, quando couber.

| # | Checkpoint | Estado | Onda |
| --- | --- | --- | --- |
| 10 | Convite de usuário no tenant | pendente | 6 |
| 11 | Settings do admin (`admin.*`) | pendente | 6 |
| 12 | Arquivar projeto (nunca o último) | pendente | 5 |
| 13 | Casca: heading, forbidden, overlay, erros | feito | 2 (F2) |
| 14 | SMTP em produção (reset, códigos e convite) | parcial | passo humano, qualquer hora |

O 10 é o que falta para fechar o 9. Os 11–14 são leftovers de 1–5 e da casca, não antecipam cobrança nem SSO.

Ordem do núcleo: 0–1 → 2 → 3 → 4 → 5–7 → 8 → 9. A fila restante segue a coluna **Onda**.

Fora desta fila (já recusado ou gancho em behavior.md): API keys (terceiro esquema em `/settings`). Settings de **um tenant** vistas pelo admin. Cobrança, webhooks, SSO, host `dashboard.`, denylist de JWT, TOTP/MFA. Rota dedicada `/pricing` (a secção `/#pricing` na landing já existe). Dois planos gratuitos (`test` / `standard`) no dashboard; pedido e staff **depois**; pago continua fora.

### Programas fora da fila numerada

**Auditoria (#145) e evolução de modelos publicados (#158).** A auditoria da organização terá revisão visual quando a auditoria dos modelos personalizados for criada, para manter o mesmo padrão. Entregues no código: trilha de auditoria append-only por persistência (plano de controle e tenant), eventos de autenticação e retenção ([ADR 0005](../architecture/decisions/0005-trilha-de-auditoria.md)); publicação por operações, chaves de unicidade compostas, afrouxar e apertar obrigatório/único, valor padrão e enumeração que só cresce ([ADR 0006](../architecture/decisions/0006-publicacao-por-operacoes.md); mapa em [modelagem.md](../architecture/diagrams/modelagem.md)). O backlog da âncora #158 foi distribuído pelas ondas da revisão (decisão do dono, 2026-10-21).

**Autenticação e e-mail (#137, #165, #168).** Entregue no código: e-mail verificado e imutável, conta sem senha, cadastro e login por código, reautenticação, Google no portal, sessões activas, registro de e-mails, organização em `Authentication::`. Trilha de decisões: [ADRs 0001–0004](../architecture/decisions/). Falta: o passo humano do 14 (SMTP) e criar o OAuth client do Google com credentials em produção.

## Revisão da plataforma

Leva a plataforma do estado actual ao posicionamento “sua planilha vira um sistema”: primeiro a fundação do backend e da nova interface, depois as features de entrada e saída de dados. Quando o código diverge deste estado desejado, refatora-se o código, e a PR que muda um contrato actualiza o doc canónico dele.

Origem (não canónica: achados, medições e o porquê de cada etapa; protótipo da visão alvo): [.agents/references/revision/](../../.agents/references/revision/).

Cada onda tem três frentes (backend, interface, features) que andam uma por faixa da esteira. A onda fecha quando as que têm conteúdo passaram nos seus critérios.

| Onda | Backend | Interface | Features | Estado |
| --- | --- | --- | --- | --- |
| 0 — fechar o aberto | #163, #164, #158 e lote `learn:pending` | decisões de interface da onda 1 | — | feito |
| 1 — fundação | R0, R1, R2 | F0, F1 | ADR de configurações; ADR da passagem entre hosts | feito |
| 2 — consolidação | R3 (#266), R4 (#270) | F2 (inclui o 13) | — | feito |
| 3 — dados e estrutura | campo de exibição do registro; lixeira com Desfazer (ADR); lote e atualização ao vivo da grade; credenciais de navegador presas ao tenant (#324); apresentação e namespaces (A11, A12, A14) nas telas de registros e de modelos | F3, F4 | — | feito (#297) |
| 4 — acesso, portal e fim da casca antiga | apresentação e namespaces (A11, A12, A14) nas telas de acesso, portal e admin | F5, F6, página própria do registro, F8; por último a F9, com todas as telas migradas | — | feito (#332) |
| 5 — API e saída de dados | chaves de unicidade na descoberta; OpenAPI dinâmica; histórico de mudanças do esquema no evento `model.published` | página de referência da API e diálogo de exportação | exportação CSV e XLSX (ADR da gem); arquivar projeto (12); arquivar atributo e modelo | pendente |
| 6 — identidade | R5 | convite e settings do admin nas telas já migradas | cadastro por método; convite (10); settings do admin (11); login automático do dashboard; Google no tenant | pendente |
| 7 — entrada de dados | chave de importação (upsert); tipos brasileiros e validações por atributo | F4 modo de ensaio; F7 importação | importação de planilha; modelar a partir de planilhas | pendente |
| 8 — ampliação | mudança destrutiva: remover/renomear valor de enumeração, converter tipo, remover atributo; clonar e exportar modelo | F7 restante: templates, onboarding, kanban, formulário público, homes em painel; atalhos de teclado em toda a jornada (PR dedicada); por último, a landing redesenhada | visões salvas, kanban, formulário público, templates; histórico por registro (depois de ADR que revise o 0005) | pendente |

**Ordem (decisão do dono, 2026-10-24).** Refatoração e migração de interface antes de feature. As ondas 2 a 4 só refatoram e migram, e a frente de features fica vazia; nenhuma feature nova começa antes de a onda 4 fechar, para nascer sobre a plataforma limpa (casca antiga removida, telas nos componentes `Ui::`, padrões de backend únicos). Exceção: o que a migração precisa para existir entra como habilitador, como o campo de exibição, que os chips de relação da F3 leem.

**Backend.** Cada etapa mantém o comportamento observável: os testes existentes passam sem mudar asserções, e a etapa acrescenta os testes que fixam o ganho.

**Desempenho, fatia futura.** A listagem de Papéis do tenant mantém o orçamento de 19 consultas da nova composição (#332). Na fatia de otimização, medir tempo de resposta, consultas e volume carregado. Em Papéis, avaliar carregar só os avatares exibidos e a contagem de membros distintos, respeitando a visibilidade dos grupos.

| Etapa | Escopo | Pronto quando |
| --- | --- | --- |
| R0 Linha de base | Orçamento de consultas (`assert_queries_count`) na listagem e na ficha de registros, nas páginas de acesso e nos endpoints de registros da API | Orçamentos registrados; o teste falha se uma página passar do teto |
| R1 Custo por pedido | Catálogo em cache por versão, com classe imutável; permissões carregadas uma vez por pedido; auxiliares N:N pré-carregados na API | `Entry.for` sem consulta com o catálogo inalterado; `allow?` repetido sem consulta; orçamentos do R0 reduzidos |
| R2 Registros | `Entry` dividido por responsabilidade; `Entry::Serializer`; contexto comum de registros (web e API); registro de tipos de atributo; `ModelAttribute` em concerns | Nenhum arquivo de `Entry` acima de ~250 linhas; serialização fora dos controllers |
| R3 Padrões | Concerns comuns a grupos/papéis de staff e tenant; guards `return if performed?` redundantes; jobs por tenant num padrão só; limites de taxa no concern `RateLimits`; teste que cruza models auditados com o catálogo | Pares staff/tenant diferem só no que é de cada persistência |
| R4 Configurações e backup | Modelo geral de configurações ([ADR 0007](../architecture/decisions/0007-configuracoes.md); migra `Access::Setting`, remove `/api/access` e `access_settings` numa PR só); snapshot semanal por tenant, com retenção e restauração | Restaurar um tenant de teste a partir do snapshot |
| R5 Passagem entre hosts | `Tenancy::Handoff`: emitido no apex, consumido no `{slug}`, uso único, validade curta, preso ao slug e ao navegador, auditado | Negativos: reutilizado, expirado, outro slug, outro navegador, usuário inexistente |

**Interface.** Ferramenta de dados calma: conteúdo à frente, neutros quentes, 13–14 px, um cromático, movimento só para explicar mudança. A identidade nova já é a oficial em [style.md](../reference/style.md); todas as telas fora da landing usam só os componentes dela desde a F8, que removeu a casca antiga e a flag.

| Fase | Escopo | Portão |
| --- | --- | --- |
| F0 Fundação | ADR da biblioteca de componentes; tokens claro/escuro; tipo; tema daisyUI remapeado; lint de classes nas views; flag | Catálogo de componentes no ar com os tokens nos dois temas |
| F1 Primitivos | ~35 componentes `Ui::` (ação, entrada, escolha, exibição, camadas, navegação, estado, estrutura) | Cada um com estados padrão, vazio, carregando, erro, desabilitado e escuro; foco visível; rótulo acessível |
| F2 Casca | AppShell, sidebar clara, topo, ⌘ K, troca de projeto, proibido (as homes atuais dentro da casca nova) | Todo o tenant navegável só com teclado (feito: `test/system/tenant_shell_test.rb`, #275). O `h1` de cada tela fica para a fase que a revisa (F3–F6) |
| F3 Dados | Grade editável, barra da coleção (abas de visão salvas na F7), painel de registro, formulário gerado, lote, atualização ao vivo | Editar um valor em até duas interações sem sair da lista |
| F4 Estrutura | Editor de modelo como construtor, inspetor de campo, canvas do projeto, progresso ao vivo | Criar tabela com três campos e uma relação sem trocar de página |
| F5 Acesso e configuração | Pessoas e acesso (pessoas, grupos, papéis com matriz e perfis), projetos, configurações, conta, atividade; telas próprias, sem a grade de registros | Dar acesso “só aos seus registros” em menos de um minuto |
| F6 Portal, auth e admin | Auth nos três hosts, provisionamento como assistente ao vivo, plano, admin nos mesmos padrões. A landing é redesenhada no fim, depois das features | Cadastro → ambiente pronto sem tela genérica |
| F7 Fluxos novos | Importação, templates, onboarding, kanban, formulário público, homes do tenant e do projeto em painel | De uma planilha a uma tabela com dados em menos de 10 min |
| F8 Fim da casca (feita) | E-mails e erros estáticos, remoção da casca antiga | Nenhuma classe de cor ou tipo em view fora dos componentes, salvo a landing até o redesenho; flag removida |
| F9 Revisão final (feita) | Transições, tema escuro, mobile, auditoria WCAG 2.2 AA, em todas as telas | Todas as telas operadas pelo teclado, com contraste AA nos dois temas e layout de 375 a 1440 px; *reduced motion* respeitado |

**Critério de pronto por tela (decisão do dono, 2026-10-30; substitui o de [interface.md](../../.agents/references/revision/interface.md) § Plano de revisão).** Enquanto a migração durar, cada tela entrega: só componentes, sem classe de cor, tipo, borda ou raio na view; os padrões P1–P8 de [telas.md](../../.agents/references/revision/telas.md); estados vazio, carregando e erro; textos em `en` e `pt-BR`; ação principal em até dois cliques; prints de desktop na PR; system test do fluxo atualizado.

**Revisão final (F9).** Acessibilidade, layout mobile, tema escuro e transições não são critério de nenhuma tela durante a migração: revisam-se de uma vez, depois da remoção da casca (#345), para tratar cada assunto num padrão só e não refazer tela. A landing tem redesenho próprio. Telas das ondas 5 a 8 seguem os padrões consolidados em [style.md](../reference/style.md). Depois da auditoria #347, o acabamento cobriu o respiro e as telas no estreito (#409), o tema escuro (#410), o editor de papéis (#413), as larguras e os painéis (#416, #417) e a passada de teclado e foco (#411).

**Como entra na esteira.**

- Uma onda = um programa: âncora `blocked` com as fatias, filhas com `Programa: #n`. Só a onda corrente tem issues.
- Quando a âncora fecha, o líder marca a onda `feito` na tabela, propõe o lote `belt-learn` e abre a onda seguinte com o dono (`belt-intake`), a partir das tabelas acima e das seções da origem. O lote da onda também acerta estas tabelas com o que mudou no caminho (nomes, etapas movidas).
- Demanda nova fora de uma onda aberta entra na tabela da onda a que pertence, não como issue.
- Dentro da onda, a fatia cujo spec depende do resultado de outra nasce quando essa fecha (ex.: as fatias da F1 depois do ADR da F0). A âncora lista essas fatias como “a criar”.
- A decisão de uma onda vem antes dela. Sem resposta, a fatia espera em `blocked` com `question`, e as outras frentes andam.
- O motivo é evitar specs velhas e fila cheia: uma spec escrita muito antes do código envelhece, porque R1–R2 mudam nomes e contratos. Dezenas de issues abertas também diluem prioridade e WIP.

**Decisões do dono por onda.** A recomendação vale até a resposta; decidido traz a data.

| Onda | Decisão | Recomendação |
| --- | --- | --- |
| 1 | Cromático no escuro | **Decidido (2026-10-21):** Violeta nos dois temas (foco e seleção estáveis); mostarda só como destaque de marca |
| 1 | Tipo | **Decidido (2026-10-21):** Geist (interface) e Geist Mono (identifiers), com números tabulares |
| 1 | Biblioteca de componentes | **Decidido (2026-10-21):** ViewComponent + Lookbook |
| 1 | daisyUI na migração | **Decidido (2026-10-21):** Base dos primitivos, só dentro dos componentes; sair dele fica para depois |
| 1 | Configurações | **Decidido (2026-10-22, [ADR 0007](../architecture/decisions/0007-configuracoes.md)):** mecanismo central com uma classe por persistência (tenant e plataforma), linhas tipadas por chave com registro em secções; preferência de pessoa não é setting; sem `/api/access` |
| 1 | Passagem entre hosts | Só o criador da organização; sem reautenticação; sem usuário verificado correspondente, cai no login do tenant; tira “SSO portal ↔ tenant” e “Google no tenant” de fora do v1 |
| 5 | Exportação | **Decidido (2026-10-23; movida da onda 2 para a 5 em 2026-10-24):** CSV e XLSX, XLSX com ADR da gem antes do código; relação como rótulo + id; arquivo como link expirável; job acima de ~5.000 linhas |
| 5 | Documentação da API | **Decidido (2026-10-23):** só autenticada; página renderizada no servidor a partir do mesmo OpenAPI |
| 8 | Homes em painel (tenant e projeto) | **Decidido (2026-10-24):** adiadas para a F7 (onda 8), quando as features existirem e der para decidir o que a home mostra; a casca nova entra com as homes atuais |
| 3 | “Publicar” na casca nova | **Decidido (2026-10-24):** continua explícito na F4 (pendências + Publish, com progresso ao vivo); esconder no aditivo volta com o posicionamento, antes da onda 7 |
| 3 | Apagar registro | **Decidido (2026-10-24):** imediato com Desfazer já na F3, com lixeira; o contrato vem num ADR antes do código |
| 3 | Campo de exibição | **Decidido (2026-10-24):** o modelo marca um atributo (texto, inteiro, enumeração ou data); sem marca, o primeiro de texto; sem nenhum, “Modelo #id”; vale na hora, sem Publish; a API não muda nesta onda |
| 4 | Transições e ajustes finos de interface | **Decidido (2026-10-25; movido para a F9 em 2026-10-30):** ficam para a revisão final, quando todas as telas estiverem na casca nova e der para tratar o movimento num padrão só; até lá as fases F3–F8 não animam troca de página. O cross-fade Dados ⇄ Estrutura testado na #306 foi desfeito por isso |
| 4 | Revisão final | **Decidido (2026-10-30):** acessibilidade, mobile, tema escuro, auditoria e transições saem do critério de cada tela e vão para a F9, depois de todas as telas migradas |
| 4 | Telas pendentes | **Decidido (2026-10-30):** desenho, padrões P1–P8 e decisões D1–D14 em [telas.md](../../.agents/references/revision/telas.md); as linhas abaixo são o resumo |
| 4 | Padrões comuns (P1–P8) | **Decidido (2026-10-30):** o cabeçalho só navega (trilha, presença, Dados · Estrutura, API, tema); criar, salvar, descartar e exportar ficam na tela. Barra da lista com a busca primeiro, tags com limite e “+N”, painel lateral único, coluna de contexto opcional em telas largas. Vale também para a grade e o editor de estrutura já migrados |
| 4 | Grade só para registros | **Decidido (2026-10-30):** acesso, projetos, organizações e atividade usam lista de leitura e painel, sem `DataGrid` nem `RecordForm`; substitui “Coleção para tudo” |
| 4 | Navegação | **Decidido (2026-10-30):** secções Tabelas, Equipe e Configuração no tenant; Plataforma, Equipe e Configuração no admin; um item por área, com abas conforme a permissão. Atividade é uma área com Auditoria e E-mails |
| 4 | Acesso | **Decidido (2026-10-30):** acesso efetivo em frases, gerado das permissões; perfis por projeto (Sem acesso, Leitura, Edita os seus, Edita tudo, Administra) e “Personalizado”; adicionar pessoa por diálogo; último acesso derivado da sessão mais recente |
| 4 | Página própria do registro | **Decidido (2026-10-30):** para leitura, com campos em duas colunas e relacionados em abas; editar na mesma página; sem chip de status nem destaque de campo, porque valem para qualquer modelo. A coluna de contexto só traz a API e os atalhos |
| 4 | Conta, preferências e início do admin | **Decidido (2026-10-30):** Conta na ordem Perfil, Grupos, Preferências, Segurança, Sessões; densidade da grade como preferência; início do admin com quatro contadores que abrem listas filtradas (exceção à decisão das homes, que segue para o tenant e o projeto) |
| 4 | Criação do ambiente e plano | **Decidido (2026-10-30):** assistente em uma coluna: Plano → Ambiente → Criação → Pronto. A tela Plano é uma comparação só. O Padrão é sem limite, e o teto de 15 pessoas aparece com os de 5 projetos e 30 tabelas. O uso fica em Configurações → Ambiente: o portal não abre o banco do tenant |
| 5 | Referência da API | **Decidido (2026-10-30):** os exemplos são o centro da página: pedido (curl, JS, Python; Bearer ou Basic) e resposta por código. Os campos são apoio, na lateral ou abaixo dos exemplos em telas estreitas; chave e exemplo se marcam um ao outro. Token, envelope e erros no mesmo formato |
| 3 | Canvas do projeto | **Decidido (2026-10-24):** layout automático no servidor, pan e zoom; nenhuma posição gravada |
| 4 | Perfis da matriz de permissões | **Decidido (2026-10-29):** predefinições na tela que preenchem a matriz; o papel guarda só as permissões, sem migration |
| 4 | Escopo da F8 | **Decidido (2026-10-29; revisto em 2026-10-30):** F8 na onda 4: casca antiga e flag removidas, `style.md` reescrito, e-mails e erros estáticos. Transições, escuro, mobile e WCAG 2.2 AA vão para a F9 |
| 4 | Provisionamento no portal | **Decidido (2026-10-29):** etapas ao vivo pelo Cable; o `behavior.md` deixa o "atualiza no próximo request" |
| 8 | Atalhos de teclado na jornada | Pedido do dono (2026-11-08). PR dedicada no fim da F7, quando importação, kanban, formulário público, templates e homes já existirem e o mapa cobrir a jornada inteira; antes da landing. Escopo: mapa único de teclas (por tela, `G` + letra para ir a áreas, Salvar/Descartar/Novo/Editar), visível na paleta (`data-command-shortcut`), no `Ui::Kbd` e na coluna de contexto, sem colidir com o navegador nem com leitores de tela. Até lá, telas novas marcam as ações com `command_attributes` para a paleta. Não é a passada de operabilidade por teclado da F9 (#411) |
| 4 | Telas com desenho próprio no mobile | **Decidido (2026-11-09):** respiro de 16 px; Papel em linhas com ações em quatro colunas, um cartão aberto por vez e no topo; Ambiente e início do portal com Abrir ao lado da identidade; início do admin em lista; Organização e Conta em abas (`Ui::Tabs` no `DetailPanel` e no `SettingsLayout`). Detalhe em [telas.md § Desenho mobile](../../.agents/references/revision/telas.md#desenho-mobile-409) (#409) |
| 4 | Landing | **Decidido (2026-10-29):** sai da F6; é redesenhada por último, depois das features, com a plataforma reformada; até lá fica como está e é a exceção do lint de classes |
| 6 | Cadastro por método e convite | Entrar com senha e código ligados, Google desligado; cadastrar desligado; novo usuário em `members`; o convite usa a mesma matriz |
| 7 | Importação | Uma chave única marcada no modelo; atualizar por padrão, com escolha na prévia; CSV primeiro, XLSX com ADR; normalização por regras, não por modelo de linguagem |
| antes da 7 | Posicionamento | Perfil primário (gestor de PME × consultor) e API como face ou recurso avançado |
| 2–4 | Refatorar antes de entregar feature | **Decidido (2026-10-24):** as features de #276–#283 (OpenAPI, exportação, arquivar projeto, histórico do esquema) saem da onda 2 e vão para a 5; nenhuma feature começa antes de a onda 4 fechar |
| — | Escopo do TCC | **Decidido (2026-10-21):** não limita o desenvolvimento, que segue todas as ondas; o recorte da escrita fecha à parte, conforme o tempo do dono |

## Entregáveis

**0 — Esqueleto.** App sobe, `/up` 200, spec em `docs/`.

**1 — Engenharia.** Workflows CI/CD e `config/deploy.yml` no git (volume `storage/`, apex + wildcard, arm64). VPS segue [setup.md](../guides/setup.md) em paralelo.

**2 — Dependências de UI + I18n + home.** [style.md](../reference/style.md): daisyUI no tema da paleta, Outfit, Phosphor (regular), tema do sistema (favicons já feitos). `en` + `pt-BR` via `t()`, locale por `Accept-Language`. Home do apex mínima na identidade (navbar + miolo). Layout é da superfície: cada casca nasce no checkpoint que a usa.

**3 — Portal.** `Platform::User` (nome, sobrenome, e-mail, senha obrigatória no cadastro; e-mail provado por código) no apex. Cadastro **sem** slug/tenant. Login/logout/reset deste host. Cookie host-only. `/dashboard`, `/dashboard/organization` e `/dashboard/account`. Casca autenticada (portal e `admin.`). Seed `users`/`admins` (`Authorization`). Grupo padrão `users` no create; `admins` restrito. `admin.` só `admins`, UI pode ser placeholder. Sem link para o admin.

**4 — Tenant.** Gem tenanted. Do dashboard: um ambiente (nome + slug) → `requested` → job → `processing` → SQLite + seed (`owners`/`members`) + clone → `success` + link em nova aba. Cancelar só antes do job começar (`canceling` → `canceled`). Erro ou cancelado: nova tentativa após 1 h. Recusa segundo ambiente em voo e slug reservado. Login `Organizations::User` no `{slug}`, com a mesma casca autenticada. Org A não lê B. Reset de senha neste host (`/password`) **já existe**; o envio do e-mail em produção é o 14.

**5 — Projeto.** Seed cria o primeiro projeto (identifier aleatório). Home do tenant continua home (`/`). Lista em `/projects` (sidebar abaixo de Home). Seletor de projeto na sidebar. Páginas de produto em `/{identifier}/…`. Owner já acessa; outro criador ganha `manage` naquele projeto. Teto 5 no plano teste. Editar e excluir (nunca o último) **já existem**. Arquivar como estado (não só apagar) é o 12.

**6 — Modelagem.** Rascunho + publicar só aditivo. Unique/required; N:1, 1:1 e N:N (modelo auxiliar com atributos extra); flag de dono; arquivo (Active Storage). Sem tabela/UI/API antes de publicar. Teto 30 modelos no plano teste (auxiliares N:N não entram).

**7 — CRUD web.** Hotwire lista/new/edit/show/delete. Seletor N:1/1:1 visível; N:N: seleção múltipla e CRUD do auxiliar. Upload. Modelo com dono: `owners` vê tudo até a 9. Servidor autoriza o POST.

**8 — API.** Feito: controlador genérico no slug (`/api/projects/{project}/{model}`); JWT (1 h) e/ou Basic; flags no tenant (HTML `/settings`, [ADR 0007](../architecture/decisions/0007-configuracoes.md)); permissão `api` (só `read`); envelope `{ data, meta }`; paginação; rate limit; download de arquivo reautorizado. Sem cookie, sem `Platform::User`. OpenAPI dinâmica entra na onda 5 da revisão; API keys seguem gancho fora da fila. JWT sem denylist é contrato do v1 (TTL 1 h; troca de senha não mata o Bearer até `exp`).

**9 — RBAC.** Feito: grupos e papéis em `/groups` e `/roles`; usuários em `/users` (senha na criação); permissão `(projeto × recurso × ação × escopo)`; `own`/`all`; `members` mínimo; anti-escalada (`covered_by?`); mesmo `Checker` na UI e na API; picker N:N na edição do grupo; show do usuário lista os grupos visíveis; no admin, CRUD de usuários/grupos/papéis (`platform_users` / `groups` / `roles`, catálogo fechado). O portal usa ownership no ambiente, não o recurso `organizations`. Falta: **convite** (e-mail; o colega define a senha) — é o 10. Sem isso o owner cria a conta do colega (com senha, ou sem senha para ele entrar por código).

**10 — Convite.** Quem tem `users` convida por e-mail no `{slug}`; o colega define a senha; **não** ganha `Platform::User`. Token de convite ≠ reset. Sem SSO (fora do v1).

**11 — Settings do admin.** HTML `/settings` no `admin.*` (plano de controle: flags, tetos, grupo padrão do portal — o TODO em `Platform::Group`). Padrão Account: um card por secção. Não é a ficha de uma org e não abre o SQLite do tenant.

**12 — Arquivar projeto.** Estado de arquivo além do destroy; nunca o último. Quem tiver `projects`.

**13 — Casca.** Heading visível nas telas de auth (`h1`); forbidden autenticado com saída; overlay da sidebar com `aria-expanded` e foco; erros Formable com `role="alert"`; cadastro nome/sobrenome empilha abaixo de `sm`. Alinha [WCAG 2.2 AA](https://www.w3.org/TR/WCAG22/) (teclado, heading, alvo) à casca que `style.md` já descreve — sem novo token de marca.

**14 — SMTP.** Código pronto: remetente e credentials de correio, falha de envio visível, registro de e-mails ([ADR 0004](../architecture/decisions/0004-registro-de-emails-enviados.md)). Falta (passo humano): cadastrar `smtp` nas credentials de produção ([infra.md](../guides/infra.md)) e confirmar um reset real. Sem isso o cadastro público e o código ficam indisponíveis no VPS e o reset não envia.
