# Roadmap

A V1.0 fecha as jornadas essenciais de acesso, modelagem, registros, auditoria e API. O fechamento reúne o redesenho das homes do tenant e do projeto, a revisão de teclado e atalhos e, por último, a publicação da nova landing. O OpenAPI dinâmico e as entregas de planilha seguem na V1.x, e os novos fluxos de produto ficam na V2.

[Comportamento atual](./behavior.md) · [Arquitetura](../architecture/overview.md) · [Integração e release](../guides/infra.md)

## Mapa de leitura

| Precisa de | Leia |
| --- | --- |
| Prioridade e escopo atual | [Revisão da plataforma](#revisão-da-plataforma), tabela das ondas 5–9 |
| Endurecimento depois da V1.0 | [Onda 9](#onda-9--endurecimento-para-produção) |
| Abrir ou corrigir a onda corrente | [Onda 9](#onda-9--endurecimento-para-produção) + [intake: conferir base remota](../../.agents/playbooks/belt-intake.md#base-atual-antes-de-alterar-a-fila) |
| Entregas adiadas | [V1.x](#v1x-após-a-landing) e [V2](#v2) |
| Fundação já entregue | [Estado](#estado) e [Etapas de referência](#etapas-de-referência) |
| Restrições e decisões anteriores | [Decisões do dono](#decisões-do-dono) |

A ordem vigente é a tabela abaixo, repriorizada na [PR #429](https://github.com/uexle/conectar/pull/429). Os relatórios de origem e as issues antigas preservam contexto; não definem prioridade. Estado operacional, dependências e aceite ficam no programa GitHub.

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
| 9 | RBAC além do owner | feito |
| 13 | Casca e acessibilidade básica (F2) | feito |
| 14 | SMTP em produção (cadastro, códigos e reset) | feito (#456) |

**Próximo passo.** A V1.0 fechou na onda 8 ([#530](https://github.com/uexle/conectar/issues/530), tag [`v1.0.0`](https://github.com/uexle/conectar/releases/tag/v1.0.0)). A onda 7 (documentação da API) está entregue ([#512](https://github.com/uexle/conectar/issues/512)). A apresentação da V1.0 aconteceu em 2026-12-08. A próxima é a [onda 9](#onda-9--endurecimento-para-produção) (endurecimento para produção), pelo [intake](../../.agents/playbooks/belt-intake.md), começando pelo lote 0.

O RBAC já cobre grupos, papéis, escopos e a criação de colegas com senha ou código. Convite com aceite próprio (10) é uma melhoria separada. O checkpoint 14 foi validado em produção com o Google na onda 5 (fatia D, #456); a varredura de logs achou valores de uso único nos logs de acesso, aceitos como risco documentado até haver observabilidade (#486). A configuração segue o [guia de infra](../guides/infra.md).

A trilha de auditoria da plataforma e do tenant, incluindo eventos de autenticação e retenção (#145), e a publicação por operações, incluindo chaves compostas e evolução não destrutiva (#158), estão entregues. A auditoria dos registros customizados e o detalhe das operações de publicação foram entregues na onda 6 (#488).

## Revisão da plataforma

As ondas 0 a 4 consolidaram o backend e a interface. As ondas 5 a 8 fecham a V1.0 na ordem abaixo. A onda 9 vem logo depois da apresentação da V1.0 e endurece a operação e a exposição pública. Ao fechar uma onda, atualize o estado na tabela. A PR de cada entrega atualiza o contrato canônico que ela mudar.

Origem (não canónica: achados, medições e o porquê de cada etapa): [.agents/references/revision/](../../.agents/references/revision/).

Backend, interface e features são frentes do plano. As faixas da esteira limitam as construções em paralelo pelos arquivos que elas tocam.

| Onda | Backend | Interface | Features | Estado |
| --- | --- | --- | --- | --- |
| 0 — fechar o aberto | #163, #164, #158 e lote `learn:pending` | decisões de interface da onda 1 | — | feito |
| 1 — fundação | R0, R1, R2 | F0, F1 | ADR de configurações; ADR da passagem entre hosts | feito |
| 2 — consolidação | R3 (#266), R4 (#270) | F2 (inclui o 13) | — | feito |
| 3 — dados e estrutura | campo de exibição do registro; lixeira com Desfazer (ADR); lote e atualização ao vivo da grade; credenciais de navegador presas ao tenant (#324); apresentação e namespaces (A11, A12, A14) nas telas de registros e de modelos | F3, F4 | — | feito (#297) |
| 4 — acesso, portal e fim da casca antiga | apresentação e namespaces (A11, A12, A14) nas telas de acesso, portal e admin | F5, F6, página própria do registro, F8; por último a F9, com todas as telas migradas | — | feito (#332) |
| 5 — acesso e identidade | R5, Google no tenant e políticas de entrada e cadastro | configuração por método e jornadas de entrada | abrir o tenant pelo dashboard, login com Google, SMTP e OAuth validados em produção. Iniciar a revisão do ADR de auditoria em preparação para a onda 6 | feito (#435) |
| 6 — histórico e auditoria | trilha de registros customizados e operações aplicadas em `model.published` | histórico na ficha do registro e consulta em Atividade | ver quem mudou o quê e quando, com autorização por tenant, projeto, modelo e escopo do registro | feito (#488) |
| 7 — documentação da API | chaves compostas na descoberta e descrição da API de cada projeto a partir do catálogo publicado | guia público no portal e referência autenticada no tenant, com validação e redesenho das duas telas | exemplos genéricos para visitantes e esquema publicado do projeto para pessoas autorizadas | feito (#512) |
| 8 — fechamento da V1.0 | validação das jornadas essenciais | ajustes da jornada, redesenho das homes do tenant e do projeto, revisão dedicada de teclado e atalhos, depois a nova landing | publicar a landing com acesso ao guia público e apresentar as jornadas disponíveis na V1.0 | feito (#530, tag v1.0.0) |
| 9 — endurecimento para produção | gems vulneráveis e release pendente (lote 0); monitoramento e alertas, backup fora da VPS com restauração testada, plano de recuperação e rollback documentado | páginas legais e contato, fontes locais e SEO das páginas públicas | MFA do staff, criptografia em repouso e `llms.txt` no segundo lote | pendente |

**Referência da API.** O guia público usa exemplos fictícios de autenticação, requisições, respostas e erros comuns. A referência autenticada lê uma descrição única da API do projeto, montada do catálogo publicado, e mostra apenas os modelos publicados e as operações autorizadas. Os exemplos passam pelo mesmo serializador da resposta. O OpenAPI dinâmico da V1.x lê essa mesma descrição, para que a referência e o esquema não divirjam. Mudanças de endpoint entram no contrato e no Postman na mesma fatia.

**Portão da V1.0.** Validar em conjunto o acesso ao ambiente, a publicação de tabela, o CRUD web e API e a consulta ao histórico. A sequência final é: ajustes essenciais → redesenho das homes do tenant e do projeto → revisão de teclado e atalhos cobrindo também essas homes → landing. As três últimas entregas ficam juntas no fechamento da onda 8. A landing apresenta as jornadas disponíveis e aponta para o guia público.

**Ordem.** As ondas 2 a 4 consolidaram a plataforma antes de abrir as novas features. A partir da onda 5, telas novas seguem os padrões de [style.md](../reference/style.md).

### Abertura da onda 7

Programa **Wave 7: API documentation**, aberto em 2026-11-15 sobre `origin/develop` `be713432`. Use esta lista para o [intake](../../.agents/playbooks/belt-intake.md). A âncora fica bloqueada; aceite, estado e dependências ficam nas issues. A tela do tenant segue a decisão “Referência autenticada da API” em [Decisões do dono](#decisões-do-dono) e a prancheta Api da [visão alvo](../../.agents/references/revision/telas.md), sem o download do OpenAPI.

| Fatia | Tipo | Prioridade | Faixa | Depende de |
| --- | --- | --- | --- | --- |
| A — Expose composite unique keys in API discovery | feature | p1 | dominio | — |
| B — Describe the project API from the published catalog | feature | p1 | dominio | A |
| C — Publish the public API guide on the portal | feature | p1 | interface | — |
| D — Show the authenticated API reference in the tenant | feature | p1 | interface | B, C |
| E — Review and redesign the API documentation screens | feature | p2 | interface | C, D |

Ordem com até dois construtores: (A ∥ C) → B → D → E.

- **A.** A descoberta (`GET /api/projects/{identifier}`) passa a trazer as chaves únicas compostas aplicadas de cada modelo, com Postman e contrato na mesma PR.
- **B.** Uma descrição por projeto e por pessoa: modelos e operações autorizados, campos (tipo, obrigatório, único, enumeração, alvo da relação, formato de arquivo e decimal) e exemplos de pedido e resposta gerados pelo serializador da API. Sem endpoint novo.
- **C.** Página pública no portal com o começo (token, Bearer e Basic, envelope, paginação, erros e rate limit) e o CRUD de registros sobre um modelo fictício, com exemplos em curl, JS e Python. Constrói o conteúdo de referência que a D reaproveita; a moldura segue a decisão “Moldura do guia público”. Corte em duas: C1 (#514) entrega o Começo no layout atual do portal; C2 entrega Registros (CRUD, coluna de campos, três colunas) sobre a C1. O link Documentação da navbar passa a abrir o guia; a landing segue na onda 8.
- **D.** Referência por projeto no tenant, a partir da B: host e identifiers reais, Bearer ou Basic, curl, JS ou Python, resposta por código e chave marcada no exemplo. Entra pela topbar, pela página do registro e pela paleta.
- **E.** Validação do dono das telas C e D no app real (claro, escuro, estreito, teclado e leitor de tela). Os achados viram o escopo; sem achados, a fatia fecha sem código.

C e D trazem capturas em claro, escuro e estreito para a validação do dono na PR.

### Onda 9 — endurecimento para produção

A V1.0 é a prova de conceito (POC) e vai à apresentação **sem** estes itens. O dono assumiu o risco em 2026-11-17: nenhum deles bloqueia o [portão da V1.0](#revisão-da-plataforma). A onda 9 abre logo depois da apresentação, antes da V1.x, e passa pelo [intake](../../.agents/playbooks/belt-intake.md) como qualquer onda. A origem é uma checklist externa de produção, cruzada com o código, o CI e os docs em 2026-11-17. Cada item abaixo foi conferido como ausente ou parcial nessa data. O que já estava feito ou não se aplica ao produto ficou de fora.

**Lote 0 — manutenção imediata.** Conferido em 2026-12-26. Vem antes dos outros lotes porque a produção roda as versões vulneráveis.

| Item | Lacuna conferida | Pronto quando |
| --- | --- | --- |
| Gems vulneráveis | O Audit diário de `develop` falha pelo menos desde 2026-12-13. O bundler-audit aponta três gems críticas (`jwt`, `omniauth`, `image_processing`) e outras de risco alto (`websocket-driver`, `oauth2`, `action_text-trix`, `rubyzip`). A mesma falha deixa vermelha a PR de minor e patch do Dependabot (#584) | Audit verde em `develop`, a #584 incorporada ou fechada e um release até `main` com o deploy verificado |
| Alertas do Dependabot | Desligados no repositório; só o Audit diário avisa | Alertas e atualizações de segurança ligados pelo dono em Settings → Code security |
| Release pendente | `develop` está à frente de `main` só com o README visual (#579, #581) | Sai no mesmo release das gems |

**Lote 1 — operação.** Torna a produção recuperável e observável. Não toca interface.

| Item | Lacuna conferida | Pronto quando |
| --- | --- | --- |
| Monitoramento e alertas | Só há `GET /up`; não há monitor externo, rastreador de erros nem alerta. A varredura de logs já aceitou o risco (#486) | Um monitor externo chama `/up` e avisa o dono quando cai; o aviso foi testado |
| Backup fora da VPS | O snapshot semanal por tenant fica no mesmo volume; o plano de controle não tem cópia agendada em `config/recurring.yml`; blobs só no volume | Cópia de tenants, plano de controle e blobs fora do host, com retenção definida |
| Restauração testada | `tenants:restore` existe, mas não há registro de restauração real | Um restore de tenant de teste a partir da cópia externa, com o resultado anotado em `infra.md` |
| Plano de recuperação | Não há runbook | Página curta em `docs/guides/`: quem age, ordem de restauração, RTO e RPO aceitos e comandos |
| Rollback | O `db:prepare` roda no boot e só avança; o [playbook de deploy](../../.agents/playbooks/deploy.md) guarda contra migração destrutiva, mas não descreve o retorno | `kamal rollback` e a regra de migração em duas etapas (adicionar agora, remover no deploy seguinte) documentados e ensaiados uma vez |
| Retenção de logs | Um arquivo de ~10 MB por contêiner; valores de uso único nos logs de acesso (#486) | Decisão registrada entre ajustar `logging.options` e enviar os logs para fora do host |

**Lote 2 — exposição pública.** Precisa da landing e do guia público publicados (ondas 7 e 8).

| Item | Lacuna conferida | Pronto quando |
| --- | --- | --- |
| Política de privacidade, termos e contato | Não existem; o cadastro coleta nome, e-mail e senha e o rodapé planejado não traz contato | Páginas publicadas e ligadas no cadastro e no rodapé, com finalidade, retenção, compartilhamento e canal do titular (LGPD) |
| Fontes locais | O layout carrega Geist do Google Fonts, o que envia o IP do visitante a terceiros | Fontes servidas pelo próprio host e a CSP sem os domínios de fontes |
| Indexação por host | `public/robots.txt` é o padrão do Rails e vale também em `admin.*` e `{slug}.*` | `X-Robots-Tag: noindex` no admin e nos tenants; só a landing e o guia indexáveis |
| SEO das páginas públicas | O layout só tem `<title>`; faltam descrição, URL canônica, Open Graph e sitemap | Cada página pública com título, descrição, canônica e imagem de compartilhamento; `sitemap.xml`; Search Console verificado e sitemap enviado |
| Velocidade em celular | A meta de LCP < 2,5 s em 4G está na spec da landing, sem medição | Medição do build de produção anexada à PR da landing ou da onda |

**Lote 3 — depois.** Sem data; entra conforme a necessidade.

- **MFA do staff.** Acesso ao `admin.*` só com senha; uma conta comprometida expõe todos os tenants. Escopo restrito ao staff (TOTP). Para clientes o MFA segue fora do plano.
- **Criptografia em repouso.** Os SQLite estão em claro. Para a V1.x, criptografia de disco na VPS; criptografia por campo só se surgir dado regulado.
- **`llms.txt`.** Opcional, depois que o guia público existir.
- **Nomes operacionais antigos.** `config/deploy.yml` ainda usa `projeto_api` no serviço e no volume, e `uexle/projeto-api` na imagem. Renomear o volume move os dados de produção, por isso depende do backup externo e da restauração testada do lote 1 e de um ensaio.
- **Input nativo perdido nos system tests.** No Chrome headless, um clique ou tecla nativa às vezes não chega à página; o sinal medido é o `pushState` de uma visita Turbo tirar o foco da janela. O `bin/retry-tests` esconde a falha, e os helpers por JS a contornam teste a teste. Pronto quando os testes que ainda usam input nativo logo depois de uma visita migrarem para os helpers ou a causa for corrigida.

**Quando voltam a valer (fora da onda).** Analytics e banner de cookies, se houver rastreamento além dos cookies funcionais; política de cancelamento e reembolso, com a cobrança.

### V1.x após a landing

| Ordem | Entrega |
| --- | --- |
| 1 | OpenAPI 3.1 dinâmico por projeto (`GET /api/projects/{identifier}/openapi.json`), gerado da descrição da API da onda 7, com o download na referência do tenant e um teste de que a resposta cumpre o esquema. A coleção Postman pode sair do mesmo gerador. |
| 2 | Exportação e importação de planilhas. Começar com exportação CSV e importação CSV para tabela existente, com prévia, validação por linha e atualização por chave marcada no modelo. XLSX segue com ADR da biblioteca. Modelar a partir da planilha continua previsto na V1.x como entrega separada da importação para tabela existente. |
| 3 | Arquivamento reversível de projeto (12). Preserva os dados, sai do seletor de ativos e bloqueia escrita e publicação na web e na API. Preservar ao menos um projeto ativo. Fechar na spec a consulta de arquivados, a reativação e o efeito no limite do plano. A exclusão segue o contrato atual da V1.0. |
| 4 | Convite com aceite próprio (10) se houver uma lacuna além de adicionar a pessoa e deixá-la entrar por código. Configurações do plano de controle no admin (11): flags, tetos e grupo padrão do portal, conforme a necessidade operacional; sem acesso ao banco do tenant. O convite preserva a identidade exclusiva do tenant e usa token próprio, distinto do reset, para o colega aceitar e definir a senha. |

A exportação segue os filtros e permissões da listagem. Relações usam rótulo e ID, arquivos usam links que expiram, e volumes acima de cerca de 5.000 linhas rodam em job. Na importação, a prévia permite escolher o tratamento de conflitos, com atualização como padrão e normalização por regras.

### V2

- Kanban, formulário público, templates, visões salvas e onboarding ampliado.
- Clonar e exportar modelos, arquivar atributos e modelos, e mudanças destrutivas de esquema, com decisão sobre recuperação antes de implementar.
- Modo de ensaio do construtor, tipos brasileiros e validações configuráveis além do necessário para importar planilhas.

API keys, acesso do admin às configurações de um tenant, cobrança, webhooks, SSO com cookie compartilhado, host `dashboard.`, denylist de JWT, TOTP/MFA de clientes e rota dedicada de preços seguem fora deste plano.

**Remanejamento.** As entregas pendentes continuam previstas nas ondas 5–9, na onda 9, na V1.x ou na V2; a reorganização muda a ordem e a versão de entrega, sem cancelar funcionalidades. Itens já fora do plano permanecem fora.

## Etapas de referência

R0–R4 e F0–F6/F8–F9 registram a fundação entregue; R5 e F7 seguem a alocação vigente nas ondas e versões acima. As tabelas de fases não são uma segunda fila.

**Backend.** Cada etapa mantém o comportamento observável: os testes existentes passam sem mudar asserções, e a etapa acrescenta os testes que fixam o ganho.

**Desempenho, fatia futura.** A listagem de Papéis do tenant mantém o orçamento de 19 consultas da nova composição (#332). Na fatia de otimização, medir tempo de resposta, consultas e volume carregado. Em Papéis, avaliar carregar só os avatares exibidos e a contagem de membros distintos, respeitando a visibilidade dos grupos.

| Etapa | Escopo | Pronto quando |
| --- | --- | --- |
| R0 Linha de base | Orçamento de consultas (`assert_queries_count`) na listagem e na ficha de registros, nas páginas de acesso e nos endpoints de registros da API | Orçamentos registrados; o teste falha se uma página passar do teto |
| R1 Custo por pedido | Catálogo em cache por versão, com classe imutável; permissões carregadas uma vez por pedido; auxiliares N:N pré-carregados na API | `Entry.for` sem consulta com o catálogo inalterado; `allow?` repetido sem consulta; orçamentos do R0 reduzidos |
| R2 Registros | `Entry` dividido por responsabilidade; `Entry::Serializer`; contexto comum de registros (web e API); registro de tipos de atributo; `ModelAttribute` em concerns | Nenhum arquivo de `Entry` acima de ~250 linhas; serialização fora dos controllers |
| R3 Padrões | Concerns comuns a grupos/papéis de staff e tenant; guards `return if performed?` redundantes; jobs por tenant num padrão só; limites de taxa no concern `RateLimits`; teste que cruza models auditados com o catálogo | Pares staff/tenant diferem só no que é de cada persistência |
| R4 Configurações e backup | Modelo geral de configurações ([ADR 0007](../architecture/decisions/0007-configuracoes.md); migra `Access::Setting`, remove `/api/access` e `access_settings` numa PR só); snapshot semanal por tenant, com retenção e restauração | Restaurar um tenant de teste a partir do snapshot |
| R5 Passagem entre hosts | Contrato do [ADR 0008](../architecture/decisions/0008-passagem-assinada-entre-hosts.md) | Consumo único mesmo sob concorrência, isolamento por slug e navegador, sessão sem crédito de autenticação recente e retorno ao login quando a passagem falhar |

**Interface.** Ferramenta de dados calma: conteúdo à frente, neutros quentes, 13–14 px, um cromático, movimento só para explicar mudança. A identidade nova já é a oficial em [style.md](../reference/style.md); todas as telas fora da landing usam só os componentes dela desde a F8, que removeu a casca antiga e a flag.

| Fase | Escopo | Portão |
| --- | --- | --- |
| F0 Fundação | ADR da biblioteca de componentes; tokens claro/escuro; tipo; tema daisyUI remapeado; lint de classes nas views; flag | Catálogo de componentes no ar com os tokens nos dois temas |
| F1 Primitivos | ~35 componentes `Ui::` (ação, entrada, escolha, exibição, camadas, navegação, estado, estrutura) | Cada um com estados padrão, vazio, carregando, erro, desabilitado e escuro; foco visível; rótulo acessível |
| F2 Casca | AppShell, sidebar clara, topo, ⌘ K, troca de projeto, proibido (as homes atuais dentro da casca nova) | Todo o tenant navegável só com teclado (feito: `test/system/tenant_shell_test.rb`, #275). O `h1` de cada tela fica para a fase que a revisa (F3–F6) |
| F3 Dados | Grade editável, barra da coleção (abas de visão salvas na F7), painel de registro, formulário gerado, lote, atualização ao vivo | Editar um valor em até duas interações sem sair da lista |
| F4 Estrutura | Editor de modelo como construtor, inspetor de campo, canvas do projeto, progresso ao vivo | Criar tabela com três campos e uma relação sem trocar de página |
| F5 Acesso e configuração | Pessoas e acesso (pessoas, grupos, papéis com matriz e perfis), projetos, configurações, conta, atividade; telas próprias, sem a grade de registros | Dar acesso “só aos seus registros” em menos de um minuto |
| F6 Portal, auth e admin | Auth nos três hosts, provisionamento como assistente ao vivo, plano, admin nos mesmos padrões | Cadastro → ambiente pronto sem tela genérica |
| F7 Fluxos novos | Homes do tenant e do projeto no fechamento da onda 8; importação na V1.x; demais fluxos no [backlog da V2](#v2) | De uma planilha a uma tabela com dados em menos de 10 min na entrega de importação |
| F8 Fim da casca (feita) | E-mails e erros estáticos, remoção da casca antiga | Nenhuma classe de cor ou tipo em view fora dos componentes, salvo a landing até o redesenho; flag removida |
| F9 Revisão final (feita) | Transições, tema escuro, mobile, auditoria WCAG 2.2 AA, em todas as telas | Todas as telas operadas pelo teclado, com contraste AA nos dois temas e layout de 375 a 1440 px; *reduced motion* respeitado |

**Critério de pronto por tela (decisão do dono, 2026-10-30; substitui o de [interface.md](../../.agents/references/revision/interface.md) § Plano de revisão).** Enquanto a migração durar, cada tela entrega: só componentes, sem classe de cor, tipo, borda ou raio na view; os padrões P1–P8 de [telas.md](../../.agents/references/revision/telas.md); estados vazio, carregando e erro; textos em `en` e `pt-BR`; ação principal em até dois cliques; prints de desktop na PR; system test do fluxo atualizado.

**Revisão final (F9).** Acessibilidade, layout mobile, tema escuro e transições não são critério de nenhuma tela durante a migração: revisam-se de uma vez, depois da remoção da casca (#345), para tratar cada assunto num padrão só e não refazer tela. A landing tem redesenho próprio. Telas novas seguem os padrões consolidados em [style.md](../reference/style.md). Depois da auditoria #347, o acabamento cobriu o respiro e as telas no estreito (#409), o tema escuro (#410), o editor de papéis (#413), as larguras e os painéis (#416, #417) e a passada de teclado e foco (#411).

## Como entra na esteira

- Uma onda = um programa: âncora `blocked` com as fatias, filhas com `Programa: #n`. Só a onda corrente tem issues.
- Quando a âncora fecha, o líder marca a onda `feito` na tabela, propõe o lote `belt-learn` e abre a onda seguinte com o dono (`belt-intake`), a partir das tabelas acima e das seções da origem. O lote da onda também acerta estas tabelas com o que mudou no caminho (nomes, etapas movidas).
- Demanda nova fora de uma onda aberta entra na tabela da onda a que pertence, não como issue.
- Dentro da onda, a fatia cujo spec depende do resultado de outra nasce quando essa fecha (ex.: as fatias da F1 depois do ADR da F0). A âncora lista essas fatias como “a criar”.
- A decisão de uma onda vem antes dela. Sem resposta, a fatia espera em `blocked` com `question`, e as outras frentes andam.
- O motivo é evitar specs velhas e fila cheia: uma spec escrita muito antes do código envelhece, porque R1–R2 mudam nomes e contratos. Dezenas de issues abertas também diluem prioridade e WIP.

## Decisões do dono

Decisões históricas preservam suas datas; a alocação vigente está na tabela de ondas e versões. A recomendação vale até a resposta; decidido traz a data.

| Onda | Decisão | Recomendação |
| --- | --- | --- |
| 1 | Cromático no escuro | **Decidido (2026-10-21):** Violeta nos dois temas (foco e seleção estáveis); mostarda só como destaque de marca |
| 1 | Tipo | **Decidido (2026-10-21):** Geist (interface) e Geist Mono (identifiers), com números tabulares |
| 1 | Biblioteca de componentes | **Decidido (2026-10-21):** ViewComponent + Lookbook |
| 1 | daisyUI na migração | **Decidido (2026-10-21):** Base dos primitivos, só dentro dos componentes; sair dele fica para depois |
| 1 | Configurações | **Decidido (2026-10-22, [ADR 0007](../architecture/decisions/0007-configuracoes.md)):** mecanismo central com uma classe por persistência (tenant e plataforma), linhas tipadas por chave com registro em secções; preferência de pessoa não é setting; sem `/api/access` |
| 3 | “Publicar” na casca nova | **Decidido (2026-10-24):** continua explícito na F4 (pendências + Publish, com progresso ao vivo). A possibilidade de esconder a ação em mudanças aditivas continua prevista para avaliação de posicionamento na onda 8; qualquer mudança exige decisão própria antes da implementação |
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
| 4 | Conta, preferências e início do admin | **Decidido (2026-10-30):** Conta na ordem Perfil, Grupos, Preferências, Segurança, Sessões; densidade da grade como preferência; início do admin com quatro contadores que abrem listas filtradas, integrados à faixa Atenção na revisão das homes da onda 8 |
| 4 | Criação do ambiente e plano | **Decidido (2026-10-30):** assistente em uma coluna: Plano → Ambiente → Criação → Pronto. A tela Plano é uma comparação só. O Padrão é sem limite, e o teto de 15 pessoas aparece com os de 5 projetos e 30 tabelas. O uso fica em Configurações → Ambiente: o portal não abre o banco do tenant |
| 7 | Referência autenticada da API | **Decidido (2026-10-30):** os exemplos são o centro da página: pedido (curl, JS, Python; Bearer ou Basic) e resposta por código. Os campos são apoio, na lateral ou abaixo dos exemplos em telas estreitas; chave e exemplo se marcam um ao outro. Token, envelope e erros no mesmo formato |
| 3 | Canvas do projeto | **Decidido (2026-10-24):** layout automático no servidor, pan e zoom; nenhuma posição gravada |
| 4 | Perfis da matriz de permissões | **Decidido (2026-10-29):** predefinições na tela que preenchem a matriz; o papel guarda só as permissões, sem migration |
| 4 | Escopo da F8 | **Decidido (2026-10-29; revisto em 2026-10-30):** F8 na onda 4: casca antiga e flag removidas, `style.md` reescrito, e-mails e erros estáticos. Transições, escuro, mobile e WCAG 2.2 AA vão para a F9 |
| 4 | Provisionamento no portal | **Decidido (2026-10-29):** etapas ao vivo pelo Cable; o `behavior.md` deixa o "atualiza no próximo request" |
| 7 | Moldura do guia público | **Decidido (2026-11-17):** conteúdo e moldura separados; o guia público e a referência do tenant mostram o mesmo conteúdo. O tenant fica dentro da casca. **Revisto (2026-11-17):** o guia público entra com o conteúdo no layout atual do portal (navbar de hoje, só o link Documentação aponta para `/docs`; painéis de código graphite); navegação, rodapé, contêiner da landing e botões de tema e idioma passam para a onda 8 (entregues no guia pela #538; a landing os reaproveita na #536); Registros vai para a fatia C2. Detalhe em [`.agents/references/landing/spec.md`](../../.agents/references/landing/spec.md#guia-público) |
| 7 | OpenAPI dinâmico | **Decidido (2026-11-15):** sai da onda 7 e entra como primeiro item da V1.x; a V1.0 não depende dele. A onda 7 entrega o guia público e a referência autenticada a partir do catálogo, e o OpenAPI lê a mesma descrição depois |
| 8 | Homes do tenant e do projeto | **Decidido (2026-11-10):** redesenhar como painéis com base nas funcionalidades já disponíveis, no fechamento da V1.0 e próximo da landing. Fazer antes da revisão final de atalhos para que ela cubra também essas telas. **Revisto em 2026-11-16, desenho validado em 2026-11-17:** o início do admin integra os contadores da D11 à faixa Atenção, com provisionamentos ao vivo, organizações recentes e atividade por permissão; `/` deixa de redirecionar e vira o painel do ambiente; leituras derivadas do que já existe são permitidas, e os Recentes passam a aceitar registros. Blocos por permissão, nunca desabilitados; secções em coluna única. Plano, canvas e questões em aberto em [`.agents/references/homes/`](../../.agents/references/homes/README.md); a PR da construção atualiza o `behavior.md`. **Respostas (2026-11-18):** cartões no desktop e linhas a 375; Atenção em frases; sem item ativo da sidebar em `/{identifier}`; nada de Atividade sem `audit:read`; sem acesso com frase genérica e os donos; Recentes só do cookie `recent_nav`; Dispensar os primeiros passos a qualquer momento (cookie); retorno depois de 3 dias, uma linha por tabela, até 4, para `/audit` filtrado com `audit:read`, senão para a tabela; quem nunca entrou vai à Atenção depois de 7 dias e sempre à Equipe. **Admin (2026-11-18):** sem incidente legível, estado calmo e link de cadastros; com incidente, contadores permitidos inclusive zeros; equipe do staff fora. **Home do projeto (2026-11-18):** com `api`, a API entra no corpo abaixo de 1440 px (Q3); Publicação só com publicação em curso ou com erro (Q8); três passos do projeto (tabela, publicar, registros), Dispensar por projeto (Q13) |
| 8 | Teclado e atalhos | **Decidido (2026-11-10):** passada dedicada depois das jornadas essenciais e do redesenho das homes da V1.0, imediatamente antes da landing. Mapa único por tela e área, com `G` + letra para navegar e atalhos para Salvar, Descartar, Novo e Editar, visível na paleta, no `Ui::Kbd` e na coluna de contexto quando aplicável. Preservar as teclas do navegador e de leitores de tela. Telas novas registram as ações na paleta. A operabilidade por teclado da F9 (#411) já foi revisada. |
| 8 | Landing | **Decidido (2026-11-10):** fecha a V1.0, com link para o guia público da API. O conteúdo apresenta as jornadas já disponíveis. Perfil primário (gestor de PME ou consultor) e destaque dado à API entram na definição editorial. |
| 8 | Design da landing | **Decidido (2026-11-17):** o design é antecipado e a entrega segue na onda 8, depois das homes e dos atalhos, com ajustes até lá. Direção, spec e canvas aprovados em [`.agents/references/landing/`](../../.agents/references/landing/README.md): papel quente com faixas graphite, produto real como argumento, jornada sticky sem scroll-jacking, ASCII de campo de densidade, H1 diferente por tema e mobile com experiência própria. Perfil primário: gestor de PME; consultor como secundário; API como segundo pilar. A landing passa aos tokens do `style.md` e deixa daisyUI e Outfit; a PR da onda 8 reescreve o § Landing do `style.md` |
| 4 | Telas com desenho próprio no mobile | **Decidido (2026-11-09):** respiro de 16 px; Papel em linhas com ações em quatro colunas, um cartão aberto por vez e no topo; Ambiente e início do portal com Abrir ao lado da identidade; início do admin em lista; Organização e Conta em abas (`Ui::Tabs` no `DetailPanel` e no `SettingsLayout`). Detalhe em [telas.md § Desenho mobile](../../.agents/references/revision/telas.md#desenho-mobile-409) (#409) |
| 6 | Valores no histórico de registros | **Decidido (2026-11-14):** só campos com a opção por atributo “Guardar valores no histórico”, desligada por padrão e indisponível para arquivo; os demais registram apenas que o campo mudou |
| 6 | Histórico na API | **Decidido (2026-11-14):** sem endpoint de histórico na onda 6 |
| 8 | Design da autenticação | **Decidido (2026-11-17):** telas de entrada, código, cadastro, senha, passagem Google e reautenticação dos três hosts em painel dividido: formulário sem cartão no papel com módulos de hairlines e a logo no topo, faixa graphite à direita com ASCII e uma janela de produto por host; transições só no formulário entre passos do mesmo fluxo; mobile com faixa no topo. Sem mudança de comportamento. Desenho aprovado e spec em [`.agents/references/auth/`](../../.agents/references/auth/README.md); entra junto ou depois da landing, que lhe dá a faixa graphite e o ASCII, e a PR reescreve o § Autenticação do `style.md` |
| 9 | Endurecimento depois da V1.0 | **Decidido (2026-11-17):** a V1.0 é a POC e segue sem monitoramento, backup externo, páginas legais, SEO e demais itens da [onda 9](#onda-9--endurecimento-para-produção), risco assumido pelo dono. A onda abre logo após a apresentação, antes da V1.x |
| 6 | Onde o histórico aparece | **Decidido (2026-11-14), revisto em 2026-11-15 (#506):** completo na página do registro; no painel lateral, a aba Histórico com os 5 últimos em resumo e o link para a página |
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

**8 — API.** Feito: controlador genérico no slug (`/api/projects/{project}/{model}`); JWT (1 h) e/ou Basic; flags no tenant (HTML `/settings`, [ADR 0007](../architecture/decisions/0007-configuracoes.md)); permissão `api` (só `read`); envelope `{ data, meta }`; paginação; rate limit; download de arquivo reautorizado. Sem cookie, sem `Platform::User`. A documentação pública e a referência por projeto entram na onda 7; o OpenAPI dinâmico, na V1.x. JWT sem denylist é contrato do v1 (TTL 1 h; troca de senha não mata o Bearer até `exp`).

**9 — RBAC.** Grupos, papéis, permissões por projeto e recurso, escopos `own` e `all` e proteção contra escalada. UI e API usam o mesmo autorizador. Quem tem permissão adiciona colegas por e-mail para entrada por código ou define uma senha. O portal usa ownership do ambiente. [Contrato de acesso](./behavior.md#acesso-dentro-do-tenant).

**13 — Casca.** Heading visível nas telas de auth (`h1`); forbidden autenticado com saída; overlay da sidebar com `aria-expanded` e foco; erros Formable com `role="alert"`; cadastro nome/sobrenome empilha abaixo de `sm`. Alinha [WCAG 2.2 AA](https://www.w3.org/TR/WCAG22/) (teclado, heading, alvo) à casca que `style.md` já descreve — sem novo token de marca.

**14 — SMTP.** Código entregue, incluindo registro de e-mails. Configurado e validado em produção na onda 5 (#456).
