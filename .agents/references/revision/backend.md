# conectar — revisão do backend e roteiro de implementação

> Referência histórica: a ordem de ondas e versões abaixo foi substituída pelo [roadmap vigente](../../../docs/product/roadmap.md#mapa-de-leitura). Consulte-o antes de usar este material no intake.


2026-10-21 · Weslei

## Resumo

A ordem recomendada é: **fechar o que está aberto, revisar a fundação do backend e só depois construir as telas de dados**. As fases F0–F2 da interface (tokens, componentes, casca) correm em paralelo, porque não dependem do backend. A base está saudável — RuboCop sem ofensas, Brakeman sem alertas, 151 arquivos de teste — e os problemas são de estrutura e de custo, não de correção.

- **Por que o backend vem antes da grade.** A grade editável, o painel lateral, o lote, a exportação e a documentação da API leem os registros pelos mesmos dois pontos que hoje são os mais caros: `Entry.for` recarrega o catálogo a cada chamada (4 consultas, ~9 ms medidos) e cada `allow?` faz 4 consultas (10 checagens = 40). Construir as telas antes é construir sobre contratos que vão mudar.
- **O que a revisão do backend ataca.** `Entry` com 888 linhas e seis responsabilidades; serialização dentro do controller da API; resolução de modelo e escopo repetida entre web e API; pares staff/tenant ~80% iguais; `Access::Setting` amarrado a um módulo; dois padrões diferentes para jobs por tenant; o tratamento de cada tipo de atributo espalhado por 12 arquivos.
- **Features pedidas.** Quase todas dependem de três peças novas de backend: um **modelo geral de configurações**, uma **passagem assinada entre hosts** (auto-login e Google no tenant usam a mesma) e um **serializador único dos registros** (API, exportação, OpenAPI e grade).
- **Esteira hoje.** Atualizado em 21/10: #163 e #164 foram entregues e o #145 foi fechado. Resta só o programa #158, que espera a sua decisão sobre o backlog dele (seção Backlog do #158). Há ainda 14 issues em `learn:pending` para o `belt-learn`.

O roteiro desenhado (seção *Ordem*) organiza tudo em seis ondas. Nenhuma issue nova foi criada: as features ficam na seção *A refinar* até você decidir as perguntas abertas.

## Mapa do backend

O backend tem ~11 mil linhas Ruby em `app/` e `lib/`: 94 arquivos de controller, 79 de model, 9 jobs e 12 helpers. A organização segue os docs: três hosts, duas persistências e namespaces sem tabela (`Authentication`, `Authorization`, `Audit`, `Formable`, `Tenancy`).

![mapa do backend · hosts, concerns, namespaces e persistências](diagrams/backend-mapa.svg)

Em destaque, os dois pontos por onde passam todas as telas de dados e a API: o `Checker` de autorização e o `Model::Entry` dos registros. O trabalho em curso de outra sessão (backfill de atributos, #163) não entrou nesta leitura.

## Pontos de ajuste

Dezessete achados, ordenados por impacto (A16 e A17 entraram na verificação de 21/10). As medições vieram de um teste descartável no ambiente de teste (SQLite local, um modelo com uma relação); em produção os números crescem com o tamanho do catálogo. Base: `develop` em `a0e4584`.

| # | Área | Achado | Evidência | Ajuste proposto | Esforço |
| --- | --- | --- | --- | --- | --- |
| A1 | Registros | `Entry.for` reaplica o catálogo inteiro a cada chamada, sob um `Monitor` global, mutando uma classe que outros threads podem estar usando | 4 consultas e ~9 ms por chamada sem nenhuma mudança; relações chamam `Entry.for` do alvo recursivamente; uma constante por tenant × tabela que nunca sai da memória | Cache por (tenant, modelo, versão do catálogo); classe imutável por versão, criada só quando a versão muda (publicação); descarte das versões antigas | M |
| A2 | Autorização | Cada `allow?` cria um `Checker` novo e consulta grupos, papéis e permissões | 4 consultas por chamada, 40 para 10; 65 chamadas de `allow?` no app, 16 em helpers e views | Carregar as permissões uma vez por pedido (memória do usuário ou `Current`) e indexar por recurso; invalidar ao trocar grupos/papéis | P |
| A3 | Registros | `Entry` faz montagem da classe, extração e conversão do payload, escolhas de relação, ligações N:N, acesso a anexos e validação | 888 linhas, ~80 métodos | Separar em `Entry::Schema` (catálogo), `Entry::Payload` (entrada), `Entry::Links`, `Entry::Choices` (consulta), `Entry::AttachmentAccess`; validação fica no `Entry` | G |
| A4 | API | Serialização dos registros mora no `Api::RecordsController` | `serialized_record`, `serialized_attribute`, `decimal_string`, `serialized_file` no controller | `Entry::Serializer` único, usado pela API, exportação, OpenAPI e JSON da grade | M |
| A5 | Registros | Web e API repetem resolver projeto, modelo publicado, classe e escopo visível | `set_published_model`, `set_entry_class`, `visible_scope` iguais nos dois controllers | Um objeto de contexto (`Organizations::RecordScope`) ou concern único, com a diferença de ator e de resposta | P |
| A6 | API | Consulta dentro de laço | `Organizations::Model.find_by` por regra N:N em `linked_ids_by_record` | Pré-carregar os modelos auxiliares uma vez | P |
| A7 | Acesso | Pares staff/tenant quase idênticos | Grupos: 61 linhas diferentes em 158; papéis: 62; `Group` dos dois módulos: 79 linhas diferentes em 124/99 | Concerns compartilhados (`Authorization::GroupAdministration` nos controllers, `Authorization::Group`/`Role` nos models) com o que é de cada persistência como *overlay*, no estilo do `Checker` | M |
| A8 | Configuração | `Access::Setting` é uma linha única com dois booleanos do módulo de acesso | Validação `single_row`; nada para autenticação, cadastro ou personalização | Modelo geral de configurações por escopo (ver *Preparação para as features*) | M |
| A9 | Controllers | *Guard* `return if performed?` em `before_action` | 16 ocorrências; o Rails já interrompe a cadeia quando um `before_action` renderiza | Remover onde o método só roda como callback (conferir caso a caso); os testes de 403/404 confirmam | P |
| A10 | Jobs | Dois padrões para varrer tenants | Purga de e-mails: um job percorre todos; purga de auditoria: um job por tenant (`with_each_tenant`) | Unificar no *fan-out* por tenant (isolamento e duração) e atualizar `rails.md` § Jobs | P |
| A11 | Apresentação | Descrição de tela dentro dos models (`listed_by`, `shown_by`) | 28 declarações; `Entry` e as trilhas incluem `Formable::Presentable` | Manter a consulta (`Queryable`) no model e levar a descrição de colunas para os componentes da nova interface (F3) | M |
| A12 | Apresentação | Helpers grandes | 1.023 linhas; `tenant_records_helper` 286, `listings_helper` 150 | Viram componentes nas fases F1–F3 da interface | (UI) |
| A13 | API | Limite de taxa próprio ao lado do `rate_limit` do Rails 8 | Contadores em `Rails.cache` com chaves por resultado; macro em 5 pontos | Manter (os contadores por sucesso/falha justificam), mas extrair para `Api::RateLimit` com os tetos num só lugar | P |
| A14 | Organização | Controllers planos com prefixo | 24 `Tenant*`, 10 `Staff*` em `app/controllers/` | Namespaces por superfície (`Tenant::RecordsController`) — só junto da migração de cada tela, para não renomear rotas duas vezes | M |
| A15 | Robustez | Sem backup por tenant | Volume do Kamal; nenhum job de snapshot | Snapshot por tenant (`VACUUM INTO`) agendado e antes de operações em massa (importação, mudança destrutiva) | M |
| A16 | Catálogo | O que cada tipo de atributo significa (coluna, conversão do formulário e do JSON, validação, serialização, exibição) está espalhado | 12 arquivos ramificam por tipo, ~55 braços `when`; a mesma regra de decimal aparece em ModelAttribute#value_fits_kind?, Entry#cast_json_value e Entry#validate_kind | Registro de tipos (Organizations::AttributeKind, uma classe por tipo) que concentra coluna, conversão, validação, serialização, schema OpenAPI e leitura de planilha; tipo novo (CPF, CEP, moeda) passa a ser uma classe | M |
| A17 | Catálogo | ModelAttribute cresceu com as fatias do #158 e concentra forma aplicada, enumeração, valores padrão e de preenchimento e provisionamento do auxiliar N:N | 399 linhas, 50 métodos, 10 callbacks; after_create cria o modelo auxiliar | Concerns ModelAttribute::Shape (aplicado, afrouxar, apertar) e ::Enumeration; o auxiliar N:N criado por uma ação explícita, não por callback | M |

**Checklist da revisão de cada arquivo.** Responsabilidade única; padrão de `docs/reference/rails.md`; consultas por pedido (N+1, consulta em laço); transação e *callbacks* (job fora da transação); autorização em toda ação; *strong params*; segredo fora de log e auditoria; teste do caminho negativo; i18n.

## Preparação para as features

As features pedidas e as dos relatórios anteriores se apoiam em quatro peças de backend: **configurações gerais**, **passagem entre hosts**, **serializador único** e **chave de importação**. Construir cada peça uma vez evita que duas features resolvam o mesmo problema de jeitos diferentes.

| Feature | O que o backend precisa antes | Depende de | Docs e decisões que mudam |
| --- | --- | --- | --- |
| Reformular settings | `Settings` geral: chaves declaradas com tipo, padrão, validação e escopo (`access`, `authentication`, `branding`…), gravadas em linhas tipadas; leitura em memória por pedido; auditoria por chave. O mesmo concern serve o tenant e o plano de controle (checkpoint 11, settings do admin). `Access::Setting` migra para ele | A8 | Novo ADR; `behavior.md` § Acesso e § API (`/api/access`); `roadmap.md` (11) |
| Cadastro por método | Matriz método × {entrar, cadastrar} nas configurações do tenant. O tenant não tem cadastro próprio hoje (o owner cria a conta): o fluxo `Authentication::SignUp` do portal passa a servir o tenant, com grupo padrão e teto do plano | Settings | ADR 0002 (“tenant: senha ou código”); `behavior.md` § Credencial |
| Login com Google no tenant | `Organizations::Identity` (única por `sub` no tenant); callback único no apex; passagem assinada de uso único para o `{slug}`; vínculo por e-mail só com as duas pontas verificadas | Settings, passagem entre hosts | ADR 0003 (a extensão já desenhada sai de “fora do v1”) |
| “Acessar organização” com login automático | `Tenancy::Handoff`: token assinado, uso único, validade de segundos, preso ao slug e ao navegador; o tenant acha o `Organizations::User` pelo e-mail verificado nas duas pontas (sem guardar id da plataforma no tenant) e abre a própria Session; evento de auditoria nos dois lados | Passagem entre hosts | `overview.md` (“SSO portal ↔ tenant: gancho”); novo ADR |
| Catálogo de auditoria no model? | Recomendação: **manter na trilha**. Categorias sem model (`session`, `password`, `request`) e o carregamento preguiçoso do Zeitwerk deixariam o catálogo incompleto em desenvolvimento, e a validação de escrita precisa da lista inteira. Acrescentar um teste que cruza todo model `audited` com o catálogo da sua trilha | — | Nenhum (confirma o ADR 0005) |
| Exportação para planilha | Serializador único + a mesma consulta da listagem (filtros e visão); CSV pela stdlib; XLSX exige gem nova; arquivo grande em job com link de download | A4 | ADR para a gem XLSX |
| Importação de planilha | **Chave de importação** por modelo: um atributo único ou uma chave composta (#160) marcada como identidade do registro, para atualizar em vez de duplicar. Leitura CSV/XLSX, job com progresso, validação linha a linha reaproveitando `Entry::Payload`, snapshot antes para desfazer | A3, A15, chave de importação | `behavior.md` § Modelagem; ADR |
| Modelar a partir de planilhas | Inferência de tipos e normalização propondo modelos; criação via `Publication` por operações (ADR 0006) | Importação | `behavior.md`; possível ADR (regras × modelo de linguagem) |
| Documentação dinâmica da API | OpenAPI 3.1 gerado do catálogo publicado, por projeto (`GET /api/projects/:p/openapi.json`), e página de referência no tenant; o *schema* sai do serializador, então documentação e resposta não divergem; a coleção Postman pode sair do mesmo gerador | A4 | `behavior.md` (“OpenAPI desejável” vira contrato); `postman/` |
| Grade editável, painel, lote (relatório de interface) | Custo por pedido baixo (A1, A2); endpoint de lote; respostas em Turbo Stream por célula; `broadcasts_refreshes` | A1, A2, A3 | `rails.md` § Hotwire |
| Visões salvas | `Organizations::View` (filtros, ordem, colunas; pessoal ou compartilhada) sobre a consulta da listagem | A11 | `behavior.md` |
| Histórico por registro | Conflita com o ADR 0005 (não auditar o CRUD dinâmico). Precisa decisão: trilha opt-in por modelo ou tabela de versões separada | Decisão | ADR 0005 |
| Tipos brasileiros, mudança destrutiva, backup | Novos `kind` (CPF/CNPJ, CEP, moeda); operações de publicação com reconstrução de tabela; snapshot por tenant | A15 | `behavior.md` § Modelagem; ADR 0006 |

## Backlog

São 29 itens: 5 da esteira (3 já concluídos em 21/10), 6 da revisão do backend, 5 da fila numerada do roadmap e 13 features (as que você listou e as dos relatórios de posicionamento e de interface). A coluna Destino é uma lista: mude o que discordar e eu ajusto o roteiro.

| Item | Origem | Estado hoje | Destino | Onda |
| --- | --- | --- | --- | --- |
| #163 Obrigatório depois de publicar, com preenchimento | Esteira (#158) | Entregue (PR #198) | **Fechar** | 0 |
| #164 Único depois de publicar, com relatório de duplicados | Esteira (#158) | Entregue (PR #199) | **Fechar** | 0 |
| #158 Programa de evolução de modelos | Esteira | Bloqueado; fatias e docs (PR #200) prontos, falta sua decisão sobre o backlog | **Fechar** | 0 |
| #145 Programa de auditoria | Esteira | Fechado | **Fechar** | 0 |
| Lote `learn:pending` (14 issues) | Esteira | Aguardando `belt-learn` | **Seguir na esteira** | 0 |
| R0 Linha de base de consultas | Este plano | — | **Revisão do backend** | 1 |
| R1 Custo por pedido (catálogo, permissões, laço da API) | Este plano | — | **Revisão do backend** | 1 |
| R2 Registros: `Entry` dividido, serializador, contexto comum | Este plano | — | **Revisão do backend** | 1 |
| R3 Padrões e duplicação (staff/tenant, guards, jobs, limite de taxa) | Este plano | — | **Revisão do backend** | 2 |
| R4 Configurações gerais e backup por tenant | Este plano + sua lista | — | **Revisão do backend** | 2 |
| R5 Passagem assinada entre hosts | Este plano | — | **Revisão do backend** | 3 |
| Cadastro por método de autenticação no tenant | Sua lista | — | **Refinar antes** | 3 |
| Login com Google no tenant | Sua lista | — | **Refinar antes** | 3 |
| “Acessar organização” com login automático | Sua lista | — | **Refinar antes** | 3 |
| Convite por e-mail (checkpoint 10) | Roadmap | Pendente | **Refinar antes** | 3 |
| Settings do admin (checkpoint 11) | Roadmap | Pendente | **Refinar antes** | 3 |
| Exportação para planilha | Sua lista | — | **Refinar antes** | 2 |
| Chave de importação + importação de planilha | Sua lista | — | **Refinar antes** | 4 |
| Modelar a partir de planilhas | Sua lista | — | **Refinar antes** | 4 |
| Documentação dinâmica da API (OpenAPI) | Sua lista | — | **Refinar antes** | 2 |
| Teste que cruza models auditados × catálogo | Sua lista (avaliar catálogo) | — | **Revisão do backend** | 2 |
| Arquivar projeto (checkpoint 12) | Roadmap | Pendente | **Seguir na esteira** | 2 |
| Casca: heading, forbidden, overlay, erros (checkpoint 13) | Roadmap | Pendente | **Interface** | 2 |
| SMTP em produção (checkpoint 14) | Roadmap | Falta cadastrar credentials | **Passo humano** | qualquer |
| Grade editável, painel lateral, lote, ⌘K | Relatório de interface (F3) | — | **Interface** | 3 |
| Tipos brasileiros (CPF/CNPJ, CEP, moeda) | Relatório de posicionamento | — | **Refinar antes** | 4 |
| Mudança destrutiva (renomear, mudar tipo, remover) | Programa #158 (fora das fatias) | — | **Refinar antes** | 5 |
| Visões salvas, kanban, formulário público, templates | Relatórios anteriores | — | **Depois** | 5 |
| Histórico por registro | Relatório de posicionamento | Conflita com ADR 0005 | **Depois** | 5 |

## Backlog do #158

O #158 só fecha quando você decidir quais ideias do backlog dele viram fatia. A recomendação é fechar a âncora agora e levar as ideias para o roteiro deste plano, onde cada uma já tem lugar: metade cai em peças que o plano constrói de qualquer jeito.

| Ideia do #158 | Onde entra no roteiro | Onda | Recomendação |
| --- | --- | --- | --- |
| Snapshot antes de reescrever tabela | É o backup por tenant (A15, etapa R4) | 2 | Fatia, dentro do R4 |
| Chaves na descoberta da API | Junto da documentação OpenAPI | 2 | Fatia |
| Campo de exibição do registro | Chips de relação e painel da grade (F3) precisam dele | 3 | Fatia, antes da F3 |
| Arquivar atributo | Reversível; a grade precisa esconder colunas sem apagar | 3 | Fatia |
| Arquivar modelo publicado | Junto do arquivar projeto (checkpoint 12) | 3 | Fatia; excluir modelo fica para a onda 5 |
| Upsert por chave | É a chave de importação | 4 | Fatia, base da importação |
| Validações por atributo | Junto dos tipos brasileiros, sobre o registro de tipos (A16) | 4 | Fatia |
| Modo de ensaio (dry-run) | Botão Verificar no editor de estrutura (F4); a pré-checagem já existe | 4 | Fatia pequena |
| Remover/renomear valor de enumeração, converter tipo, remover atributo | Mudança destrutiva; depende do snapshot e do registro de tipos | 5 | Fatias, depois de R4 e A16 |
| Clonar / exportar-importar modelo | Base dos templates | 5 | Fatia |
| Renomear identifier | Quebra clientes da API; renomear o nome de exibição já existe | — | Adiar |
| Histórico de mudanças do esquema | A publicação já é auditada (`model.published`, `publication_failed`); falta só listar as operações no evento | 2 | Ajuste pequeno no R3 |
| Índice de busca | Só se a linha de base (R0) mostrar filtro lento | — | Adiar |
| Coluna calculada | Escopo de produto ainda aberto | — | Adiar |

Outra pendência que apareceu nesta verificação: o `roadmap.md` ainda diz que os eventos de autenticação e a retenção “seguem nas suas fatias”, mas #181 e #182 já entregaram os dois. É uma correção de uma linha, que cabe no `belt-learn` do lote.

## Ordem

Seis ondas, cada uma com três frentes. Uma onda termina quando as três células da linha passaram nos seus critérios; dentro da onda, as frentes andam em paralelo, até dois agentes na esteira.

![roteiro · seis ondas × três frentes](diagrams/backend-ondas.svg)

- **Backend antes da grade, não antes de tudo.** R0–R2 (onda 1) mudam o custo e a forma de ler registros, que a F3 consome. Tokens, componentes e casca (F0–F2) não dependem disso e começam juntos.
- **Configurações antes da identidade.** Cadastro por método, Google no tenant e settings do admin leem o modelo geral de configurações (R4); login automático e Google usam a mesma passagem entre hosts (R5). Os ADRs dessas duas peças se decidem na onda 1, para a implementação não esperar.
- **Serializador antes de OpenAPI e exportação.** Os dois saem na onda 2 porque leem o mesmo `Entry::Serializer` do R2: a documentação descreve exatamente o que a API devolve.
- **Chave antes da importação.** A chave de importação (onda 4) reaproveita as chaves compostas do #160; a importação precisa dela e do backup por tenant (R4) para poder desfazer.
- **O que não depende de nada** — SMTP em produção (passo humano) e arquivar projeto — entra quando houver folga.

## Plano de revisão do backend

Seis etapas, cada uma uma issue `refactor`/`chore` na esteira com **comportamento observável inalterado**: os testes existentes passam sem mudar asserções, e cada etapa acrescenta os testes que fixam o ganho. Ações A11, A12 e A14 (apresentação e namespaces) andam com as fases da interface, não aqui.

| Etapa | Escopo | Achados | Critério de pronto |
| --- | --- | --- | --- |
| R0 Linha de base | Testes de orçamento de consultas (`assert_queries_count` do Rails) na listagem e na ficha de registros, nas páginas de acesso e nos endpoints de registros da API | — | Orçamentos atuais registrados; CI falha se uma página passar do teto |
| R1 Custo por pedido | Cache de catálogo por versão com classe imutável; permissões carregadas uma vez por pedido; pré-carga dos auxiliares N:N na API | A1, A2, A6 | `Entry.for` sem consulta quando o catálogo não mudou; `allow?` repetido sem consulta; teste de concorrência (publicar enquanto outro thread lê); orçamentos do R0 reduzidos |
| R2 Registros | `Entry` dividido em objetos com uma responsabilidade; `Entry::Serializer`; contexto comum de registros para web e API; registro de tipos de atributo; ModelAttribute em concerns | A3, A4, A5, A16, A17 | Nenhum arquivo de `Entry` acima de ~250 linhas; serialização fora de controllers; o mesmo objeto resolve modelo e escopo nas duas superfícies |
| R3 Padrões e duplicação | Concerns compartilhados de grupos/papéis (controllers e models); remoção dos *guards* redundantes; jobs por tenant num padrão só; `Api::RateLimit`; teste do catálogo de auditoria | A7, A9, A10, A13 | Pares staff/tenant com a diferença só no que é de cada persistência; `rails.md` atualizado (§ Jobs, § onde colocar um concern) |
| R4 Configurações e robustez | Modelo geral de configurações, com migração de `Access::Setting` (contrato de `/api/access` mantido); snapshot por tenant agendado e sob demanda | A8, A15 | ADR aprovado; `/settings` e `/api/access` iguais por fora; restaurar um tenant de teste a partir do snapshot |
| R5 Passagem entre hosts | `Tenancy::Handoff`: emitir no apex, consumir no `{slug}`, uso único, validade curta, preso ao slug e ao navegador, auditado | — | Testes negativos: token reutilizado, expirado, de outro slug, de outro navegador, usuário inexistente no tenant |

**Como cada etapa entra na esteira.** Uma issue por etapa via `belt-intake`, com este quadro como spec inicial; R1 e R2 podem ser fatiadas em duas PRs cada. R0 vem primeiro porque é a régua das outras. A revisão de interface usa os mesmos critérios do relatório visual; a de backend acrescenta o *checklist* da seção *Pontos de ajuste*.

## A refinar antes da esteira

Cada feature abaixo vira issue pelo `belt-intake` quando as perguntas dela tiverem resposta. Ao lado, a sugestão padrão.

| Feature | Perguntas em aberto | Sugestão |
| --- | --- | --- |
| Configurações gerais | Quais escopos (tenant, plataforma, pessoa)? Linhas tipadas por chave ou colunas numa linha única? Quem edita cada escopo? | Linhas tipadas com registro declarado das chaves; escopos tenant e plataforma agora, pessoa depois; edição pelo recurso `settings` do catálogo |
| Cadastro por método | Padrões da matriz? Grupo do novo usuário? Restringir por domínio de e-mail? Exige aprovação? Como impedir que o owner se tranque fora? | Entrar: senha e código ligados, Google desligado; cadastrar: tudo desligado; novo usuário em `members`; domínio opcional; sempre um método de entrada que o owner consegue usar |
| Convite (checkpoint 10) | O convite usa a mesma matriz (o convidado escolhe senha, código ou Google)? | Sim: refinar junto do cadastro por método |
| Google no tenant | Um client OAuth para todos os tenants? Vínculo automático por e-mail? | Client único com callback no apex (ADR 0003); vínculo só com as duas pontas verificadas |
| Login automático do dashboard | Só o criador da organização ou qualquer conta do portal com o mesmo e-mail? Exige autenticação recente no portal? E se o usuário do tenant foi removido ou não está verificado? | Só o criador; sem exigir reautenticação; sem usuário verificado correspondente, cai no login normal do tenant |
| Exportação | CSV, XLSX ou os dois? Relações como id ou rótulo? Arquivos como link? Limite síncrono? | CSV primeiro; rótulo + id; link expirável; até ~5.000 linhas na hora, acima em job |
| Chave de importação e importação | Qual chave identifica o registro? Em conflito: atualizar, ignorar ou recusar a linha? Gem para XLSX? | Uma chave única marcada no modelo; atualizar por padrão, com escolha na prévia; CSV primeiro e XLSX com ADR |
| Modelar a partir de planilhas | Regras determinísticas ou modelo de linguagem? | Regras (explicáveis e mensuráveis para o TCC) |
| Documentação da API | Pública ou só com sessão/credencial do tenant? Visualizador renderizado no servidor ou JS vendorizado? | Só autenticada; página renderizada no servidor a partir do mesmo OpenAPI, sem Node |
| Histórico por registro | Trilha opt-in por modelo publicado ou tabela de versões? | Adiar até a grade nova existir; decidir num ADR que revise o 0005 |

## Decisões pendentes

- [ ] Aprovar a ordem: fechar o aberto → revisão do backend R0–R2 antes da grade, com interface F0–F2 em paralelo
- [ ] Abrir as seis etapas R0–R5 como issues na esteira (via `belt-intake`)
- [ ] Rodar o `belt-learn` no lote `learn:pending`
- [ ] Manter o catálogo de auditoria na trilha (com o teste cruzado) em vez de movê-lo para os models
- [ ] Aceitar que login automático e Google no tenant tiram “SSO portal ↔ tenant” e “Google no tenant” de *Fora do v1* (`overview.md`, ADR 0003)
- [ ] Responder as perguntas da seção anterior para as features que devem entrar primeiro (sugestão: configurações, OpenAPI, exportação)
- [ ] Decidir o backlog do #158 (recomendação na seção Backlog do #158) e fechar a âncora
