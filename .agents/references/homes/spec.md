# Spec de design — homes do tenant, do projeto e do admin

Plano de 2026-11-16 para o canvas e para a construção no fechamento da onda 8 (antes da passada de teclado e atalhos e da landing). Desenho validado pelo dono em 2026-11-17 com um ajuste (secções não ficam lado a lado, ver [Princípios](#princípios)); o canvas resolve a forma e as [questões em aberto](#questões-em-aberto) ficam para a spec da issue. Fora do que está aqui valem o [style.md](../../../docs/reference/style.md), os padrões P1–P8 de [telas.md](../revision/telas.md#padrões-comuns) e as [decisões do dono](../../../docs/product/roadmap.md#decisões-do-dono). **Não é canônico**: a PR da onda 8 leva ao `behavior.md` e ao `roadmap.md` o que for aprovado.

## Mapa de leitura

| Precisa de | Seção |
| --- | --- |
| O que foi decidido e o que muda | [Decisões](#decisões) |
| Como uma home deve pensar | [Princípios](#princípios) · [Referências](#referências) |
| Quem usa e em que momento | [Perfis](#perfis) · [Momentos](#momentos) |
| O que cada home mostra | [Blocos](#catálogo-de-blocos) · [Ambiente](#home-do-ambiente-) · [Projeto](#home-do-projeto-identifier) · [Admin](#início-do-admin) |
| De onde vêm os números | [Dados](#dados) |
| O que desenhar | [Canvas](#canvas) |

## Decisões

Respostas do dono em 2026-11-16:

1. **Escopo:** tenant (`/`), projeto (`/{identifier}`) **e** admin. O início do admin (D11, quatro contadores) é revisto junto; os contadores continuam como base, e a revisão reabre a D11 (registrar no roadmap na PR).
2. **`/` vira o painel do ambiente** e deixa de redirecionar. O item Início da sidebar e o lockup apontam para `/`; a home do projeto vira o painel das tabelas, alcançada pelo seletor de projeto e pela secção Tabelas.
3. **Leituras derivadas permitidas:** tudo o que se calcula do que já existe (registros, auditoria, sessões, plano, publicação, e-mails). Recentes passam a aceitar **registros** (hoje proibido em `behavior.md` § Tenant). Feature futura (importação, visões salvas, convite com aceite) só aparece como selo de versão, sem ocupar espaço fixo.

## Princípios

Uma home de ferramenta de dados é **operacional**, não analítica. Ela responde, nesta ordem:

1. **O que precisa de mim?** Atenção: falhas, pendências, limites. Some quando não há nada.
2. **Onde eu continuo?** Recentes da pessoa (tabelas, registros, telas) e o caminho para as tabelas.
3. **O que mudou desde que saí?** Atividade recente que a pessoa pode ver, curta, com link para a lista completa.

Regras derivadas:

- **Composição por permissão.** Cada bloco tem uma assinatura de permissão; sem ela o bloco **não aparece** (nunca desabilitado). Não há tela "vazia por falta de permissão" quando há qualquer acesso.
- **Todo número abre uma lista filtrada** (como a D11). Nada de gráfico de vaidade, sparkline decorativa ou contador sem destino.
- **Momento muda a home, não a pessoa.** Primeiros passos (derivados do estado real) ocupam o topo enquanto há passos pendentes e somem quando concluídos; o painel de operação assume depois.
- **Secções em coluna única (dono, 2026-11-17).** Secções diferentes não dividem a largura. A única exceção é um par padronizado de cartões do mesmo tamanho (Equipe e Plano e uso no ambiente), lado a lado numa linha própria; Atividade e as listas ocupam a largura inteira.
- **Sem widgets configuráveis** na V1.0: ordem fixa, decidida aqui. Densidade do style.md (14 px, cartões com hairline, sem sombra).
- **P1 vale:** o topo só navega. Ações (Novo registro, Novo projeto, Adicionar pessoa) ficam na página, no bloco a que pertencem, principal por último.
- **⌘K é parte da home:** um campo "Buscar ou ir para…" no topo da página é atalho visível para a paleta, não uma busca nova.
- **P8:** coluna de contexto de 260 px só a partir de 1440 px (API do projeto, equipe presente, atalhos no fim). Nada essencial nela.
- **Mobile 375 px:** uma coluna, Atenção primeiro, depois Continuar; tabelas em lista de linhas de 56–64 px como o `MobileAdminInicio`.

## Referências

Copiar o **detalhe**, nunca a tela.

| Produto | O que observar |
| --- | --- |
| Linear (Inbox, My issues) | Separar "o que é meu" do resto; contagem que leva à lista |
| Attio (Home) | Registros recentes e ações rápidas junto dos objetos; tom calmo |
| Airtable (Home) | Abrir onde parou: recentes por base, sem painel analítico |
| Supabase (Project overview) | Primeiros passos que viram painel; URL e chaves da API à mão |
| Vercel (Overview) | Grade de projetos com a última atividade de cada um |
| Stripe (Dashboard) | Faixa "precisa de ação" acima de tudo, só quando há ação |
| GitHub (Dashboard) | Feed curto de atividade com link para o completo |

## Perfis

Tenant. O papel é uma combinação de permissões; a home lê as permissões, não o nome do papel.

| Perfil | Assinatura típica | Precisa da home para | Blocos principais |
| --- | --- | --- | --- |
| Dono do ambiente (gestor de PME) | `owners` (`manage *`) | Ver se a operação anda, resolver pendências, convidar gente | Atenção, Projetos, Equipe, Plano, Atividade |
| Construtor / consultor | `schema` + `projects` em um ou mais projetos | Rascunhos, publicação, estrutura, entregar a equipe | Primeiros passos, Tabelas com rascunhos, Publicação, API |
| Operador (edita tudo ou os seus) | modelos com `update` (`all`/`own`) | Voltar ao trabalho em 1 clique, criar registro | Continuar, Tabelas com Novo, Seus registros recentes |
| Leitor | modelos com `read` | Achar um registro | Buscar, Tabelas, Recentes |
| Integrador | `api` + leitura dos modelos | Host, identifier, token, referência | Bloco API, Tabelas com identifier mono |
| Gestor de equipe | `users`/`groups`/`roles`, sem dados | Quem nunca entrou, grupos, papéis | Equipe, Atenção (pessoas sem entrada) |
| Auditor | `audit:read` (e/ou `emails:read`) | O que mudou, recusas, falhas de e-mail | Atividade, Atenção (e-mails que falharam) |
| Membro sem acesso | só `members` | Saber por quê e a quem pedir | Estado "sem acesso" com os donos a contatar |

Admin (staff em grupo restrito; acesso por recurso):

| Perfil | Assinatura | Precisa |
| --- | --- | --- |
| Operação da plataforma | `organizations`, `emails`, `audit` | Incidentes de provisionamento, fila ao vivo, e-mails que falharam |
| Suporte | `organizations`, `platform_users` (leitura) | Achar uma organização ou dono em segundos e abrir a ficha |
| Auditor | `audit` | Eventos recentes da plataforma e recusas |
| Admin de staff | `groups`, `roles` | Quem tem acesso ao admin |

## Momentos

| Momento | Sinal no estado | O que a home faz |
| --- | --- | --- |
| Primeiro acesso do dono | projeto semente sem tabela publicada | Primeiros passos no topo: criar tabela → publicar → adicionar registros → adicionar pessoa → testar a API. Cada passo marca sozinho |
| Construção | rascunhos ou publicação em curso/falhou | Faixa de publicação com o estado ao vivo; falha vai para Atenção |
| Convidado no primeiro dia | primeira sessão da pessoa | Saudação de boas-vindas curta com o que ela pode fazer (frase do acesso efetivo, D3) e as tabelas dela |
| Uso diário | — | Continuar + Tabelas; Atividade curta |
| Retorno após ausência | última sessão anterior > 3 dias | "Desde a sua última visita": contagem de mudanças nas tabelas dela, com link para a Atividade filtrada |
| Vários projetos | > 1 projeto visível | Home do ambiente com a grade de projetos; com 1 só, o ambiente mostra as tabelas desse projeto direto |
| Perto do limite (Teste) | uso ≥ 80 % de projetos, tabelas ou pessoas | Atenção para quem tem `settings`; barra no bloco Plano |
| Falha operacional | publicação falhou, e-mail falhou em 24 h | Atenção com link para o detalhe |
| Sem acesso | nenhum projeto e nenhuma área legível | Estado vazio com os donos e o motivo |

Admin: incidente (ambientes com erro), triagem diária (fila, e-mails), consulta de suporte (busca de organização/dono), acompanhamento (cadastros novos).

## Catálogo de blocos

| Bloco | Conteúdo | Permissão | Onde |
| --- | --- | --- | --- |
| Topo | Saudação pelo horário + nome; descrição de uma linha; campo "Buscar ou ir para… ⌘K" | todos | ambiente, projeto, admin |
| Atenção | Lista curta (até 4) de itens acionáveis, cada um com tom do `Ui::Status`, frase e destino | por item | os três |
| Primeiros passos | Checklist derivada do estado, com progresso; dispensável depois de concluída | `projects`/`schema` | ambiente, projeto |
| Continuar | Recentes da pessoa: tabelas, registros (campo de exibição + tabela), telas; até 6 | todos | ambiente, projeto |
| Projetos | Cartões: nome, identifier mono, nº de tabelas, última mudança (avatar + tempo); Novo projeto | `projects:read` ou projeto visível | ambiente |
| Tabelas | Cartões ou linhas por modelo publicado: nome, contagem de registros, última mudança, "Novo" se `create`; rascunhos e Estrutura para `schema` | leitura do modelo | projeto (e ambiente com 1 projeto) |
| Publicação | Estado do último publish (em curso, falhou, pendências) | `schema` | projeto |
| Atividade | 5–8 eventos recentes em frases (registros e configuração), link para Atividade filtrada | `audit:read`; registros pelo escopo de leitura | ambiente, projeto, admin |
| Equipe | Pessoas (avatares), quem nunca entrou, Adicionar pessoa | `users:read` | ambiente |
| Plano e uso | Barras de projetos/tabelas/pessoas contra o teto (Teste); só contagens no Padrão | `settings` | ambiente |
| API | Host do tenant, identifier, link para a referência (onda 7), Bearer/Basic | `api` | coluna de contexto do projeto |
| Atalhos | `Ui::Kbd` da tela (reservado para a passada de teclado) | todos | coluna de contexto |

## Home do ambiente (`/`)

Ordem: Topo → Atenção → "Desde a sua última visita" (só no retorno) → Primeiros passos (se houver) → Continuar → Projetos (ou Tabelas, se só 1 projeto) → Equipe e Plano e uso em dois cartões iguais lado a lado (um só ocupa a linha) → Atividade em largura inteira. Coluna de contexto ≥ 1440: ambiente (endereço, plano), atalhos.

## Home do projeto (`/{identifier}`)

Ordem: Topo (kicker com o projeto, título = nome) → Atenção do projeto (publicação falhou, rascunhos) → Primeiros passos do projeto (se não houver tabela publicada) → Publicação (com `schema`; "Tentar de novo" na falha) → Tabelas (bloco principal) → Continuar (registros e tabelas deste projeto) → Atividade do projeto. Coluna de contexto ≥ 1440: API do projeto, equipe com acesso (avatares), atalhos.

## Início do admin

Mantém os quatro contadores da D11 como faixa Atenção (ambientes com erro, na fila ou criando, e-mails que falharam em 24 h, cadastros em 7 dias), cada um abrindo a lista filtrada. Acrescenta: busca de organização ou dono (atalho para a lista com `q`), provisionamentos ao vivo (fila com fase e percentual), organizações recentes, atividade da plataforma (eventos e recusas recentes). Blocos somem sem o recurso.

## Dados

Leituras derivadas, sem endpoint nem tabela nova, salvo o que a construção decidir:

| Dado | Fonte |
| --- | --- |
| Contagem e última mudança por tabela | tabela do modelo (`count`, `updated_at` máx.) ou `record.*` na auditoria |
| Recentes de registro | cookie `recent_nav` estendido a registros (só os que a pessoa ainda pode ler) |
| Atividade e "desde a última visita" | `Organizations::AuditEvent` filtrado pela autorização da onda 6; última sessão anterior |
| Primeiros passos | estado real: modelos publicados, registros, pessoas além do dono, `token.issued` |
| Publicação | `model.publish_requested` / `published` / `publication_failed` |
| Plano e uso | o mesmo de Configurações → Ambiente |
| Pessoas que nunca entraram | último acesso derivado da sessão (D12) |
| Admin | registry de organizações, `Platform::AuditEvent`, e-mails da plataforma |

Orçamento de consultas (R0) entra no aceite da construção.

## Canvas

Um canvas novo, "conectar — homes", no mesmo formato da visão alvo e do canvas da landing (claude.ai, Design). Dados fictícios da **Loja Aurora** (Clientes 1.284, Pedidos 3.912, Produtos 412, Fornecedores 38; pessoas Ana Lima — dona, Rafael Costa, Marina Silva; staff Rita no admin). Desktop 1440 px e mobile 375 px; claro e um conjunto no escuro. Casca real: sidebar D1, topbar P1, componentes `Ui::`.

| Página | Pranchetas |
| --- | --- |
| Mapa | Matriz perfil × bloco e momento × bloco, legível como diagrama |
| Ambiente | Dona em operação (interativa: trocar perfil por `?state=`); primeiro acesso; retorno após ausência; perto do limite; membro sem acesso |
| Projeto | Dona/construtor com rascunho e publicação falhada; operador "edita os seus"; leitor; integrador (coluna API) |
| Admin | Operação com incidente; dia calmo; suporte (só organizações e usuários) |
| Mobile | Ambiente, Projeto e Admin a 375 px |
| Escuro | Ambiente e Projeto |
| Peças | Blocos novos isolados com estados (padrão, vazio, carregando, erro): Atenção, Primeiros passos, cartão de tabela, cartão de projeto, item de atividade, uso do plano |

Para comparar no canvas (o dono escolhe): Tabelas em **cartões** vs em **lista de linhas**; Atenção como **faixa de contadores** (estilo D11) vs **lista de frases**.

## No canvas, além desta spec

- Nenhum botão primário escuro nas homes, salvo o passo atual dos Primeiros passos: Novo, Novo projeto, Adicionar pessoa e Nova tabela são secundários `sm`, porque a home não tem uma ação principal única.
- No Admin, a busca de organização ou dono fica no cabeçalho de Organizações recentes; o Topo mantém só o ⌘K.
- Pessoas fictícias extras: Diego Alves (gestor), Bruno Teixeira (integrador), Mariana Souza (sem acesso), Carla Nunes e Paulo Reis (nunca entraram), Tiago Reis (suporte).

## Questões em aberto

Para a spec da issue de construção (o dono decide):

1. Tabelas em cartões ou em lista de linhas (`ProjetoTabelasLista`)?
2. Atenção em frases (tenant) e contadores (admin), ou uma forma só? Contador zerado visível contraria "some quando não há nada".
3. Integrador abaixo de 1440 px: a API sobe para o corpo quando a pessoa tem `api`?
4. Home do projeto na sidebar: qual item fica ativo e como se chega lá?
5. Atividade para quem não tem `audit:read`: eventos de registro do próprio escopo ou nada? (No canvas: nada.)
6. "Sem acesso": o motivo derivado da auditoria expõe um evento a quem não tem `audit:read`; manter ou frase genérica?
7. Admin de staff (`groups`, `roles`) ganha um bloco Equipe do admin?
8. Bloco Publicação fixo para `schema` ou só com publicação em curso ou falhada?
9. "Criados por você" entra no orçamento de consultas ou fica só o recente do cookie?
10. Primeiros passos: "Dispensar" só no 5 de 5 ou antes?
11. Retorno: limiar de 3 dias e contagem por tabela.
12. Gestor de equipe: pessoas que nunca entraram em Atenção e em Equipe, ou só num lugar?

## Fora

Widgets configuráveis, gráficos analíticos, kanban e visões salvas (V2), importação e exportação (V1.x, só selo), mapa de atalhos (passada seguinte; aqui só o espaço reservado).
