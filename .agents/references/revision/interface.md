# conectar — revisão visual e plano de telas

> Referência histórica: a ordem de ondas e versões abaixo foi substituída pelo [roadmap vigente](../../../docs/product/roadmap.md#mapa-de-leitura). Consulte-o antes de usar este material no intake.


2026-10-20 · Weslei

## Resumo

A direção proposta é uma **ferramenta de dados calma**: conteúdo em primeiro plano, neutros quentes pouco saturados, texto de 13–14 px, um único cromático (o violeta da logo) e movimento só para explicar o que mudou. É a família de Linear, Attio e Notion, ajustada à grade de dados de um Airtable. As logos ficam como estão; tudo o resto pode mudar.

- **Identidade.** A sidebar Graphite escura sai do tema claro; o tipo passa de Outfit 16 px para Geist 14 px com números tabulares; o raio sobe de 4 para 6–8 px; a sombra volta, só nas camadas flutuantes. O violeta vira o cromático dos dois temas, e o mostarda fica para destaques de marca.
- **Componentes.** Uma biblioteca interna em ViewComponent, documentada no Lookbook, com classes semânticas `ui-*` em CSS. As telas passam a compor componentes e deixam de carregar listas de classes Tailwind.
- **Interação.** Grade editável no lugar da lista + modal, painel lateral de registro, paleta de comandos (⌘K), atualização ao vivo por Turbo Streams, transições de página e um canvas com o diagrama das tabelas.
- **Plano.** Nove fases, das fundações ao polimento, cobrindo as cerca de 50 telas dos três hosts. Cada fase fecha com um critério de pronto por tela.

A visão alvo está desenhada num protótipo navegável, ligado na seção *Visão alvo*.

## Diagnóstico

A casca atual é coerente e bem documentada (`docs/reference/style.md`), mas foi desenhada para formulários de cadastro, não para trabalhar dados: tudo tem o mesmo peso, a 16 px, dentro de cartões Paper-2, ao lado de uma sidebar escura que disputa a atenção com o conteúdo. Capturas da versão atual, em 1440 × 900:

![Lista de registros atual](images/registros-atual.png)

![Editor de modelo atual](images/editor-modelo-atual.png)

![Home do projeto atual](images/home-projeto-atual.png)

| Aspecto | Hoje | Efeito na experiência |
| --- | --- | --- |
| Sidebar | Bloco Graphite flutuante, 256 px, ícones duotone, todos os modelos listados | É o elemento mais forte da tela; com 30 modelos vira uma lista longa que empurra Acesso e Configuração para fora da vista |
| Tipo e densidade | Outfit 16 px em tudo; linhas de tabela altas; cabeçalho em maiúsculas 14 px/700 | Uma lista mostra poucas linhas; o cabeçalho grita mais do que os dados; Outfit não tem números tabulares para alinhar valores |
| Superfícies | Cartão Paper-2 com borda em quase toda tela; barra Graphite em cima da lista | Moldura sobre moldura; a home do projeto é uma lista de links dentro de um cartão |
| Cor | Accent no claro, Mustard no escuro; botões neutros | Bom controle de cromático; mas a seleção e o foco mudam de cor entre temas, e o Mustard também é o *warning* |
| Formulários | Campos empilhados de largura total; rótulo = identifier cru (“ident”, “novo”); data no formato do navegador (mm/dd/yyyy) | Leitura lenta, sem agrupamento, sem ajuda contextual; inconsistente com a interface pt-BR |
| Interação | Lista paginada → modal ou página → salvar → voltar; publicar como passo explícito | Cada edição custa 3–4 cliques e uma troca de contexto |
| Busca ⌘K | Caixa na sidebar com o atalho desenhado | Promete uma paleta de comandos que ainda não existe |
| Estados | Vazio = texto; carregamento = spinner de daisyUI; erros em alerta no topo | Sem orientação sobre a próxima ação; erro longe do campo |
| Código das telas | 118 views, 814 atributos `class`, até 36 classes num só elemento | Difícil de ler e de manter igual; a regra de “não extrair wrapper de campo” multiplica as repetições |

O que vale manter: as logos, a ideia de “mono = voz da máquina”, o botão padrão neutro, hairlines no lugar de sombras pesadas, i18n e o cuidado com tema claro/escuro.

## Direção de estilo

O estilo que mais se adequa é o de **ferramenta de dados calma** (*calm productivity*): quem usa o conectar passa horas olhando tabelas e registros, então a interface deve recuar e os dados avançar. As alternativas perdem para esse perfil: o estilo colorido e lúdico (Monday, ClickUp) faz ruído numa grade densa; o *glass*/neon cansa e envelhece rápido; o corporativo pesado (ERPs) assusta quem vem da planilha.

**Traços da direção**

- Neutros quentes e pouco saturados, com profundidade feita por passos de luminosidade, não por sombra.
- Chrome recuado: sidebar mais clara que o conteúdo no tema claro, ícones menores e em menor número, separadores suaves.
- Densidade de ferramenta: 13–14 px no corpo, linhas de 32–36 px, grade de 4 px, com opção de densidade confortável.
- Um único cromático para foco, seleção e ação principal; status com cores próprias e discretas.
- Teclado primeiro: ⌘K, atalhos visíveis, nada que dependa só de *hover*.
- Movimento curto (120–200 ms) que mostra de onde veio e para onde foi o que mudou.

**Referências**

| Referência | O que levar | O que não levar |
| --- | --- | --- |
| [Linear — refresh de mar/2026](https://linear.app/now/behind-the-latest-design-refresh) | Cinza mais quente e menos saturado; sidebar esmaecida para priorizar o conteúdo; menos ícones e menores; separadores mais suaves e em menor número; mudanças entregues atrás de *feature flag* | O tema escuro quase preto como padrão; o vocabulário de issues |
| [Linear — tokens e densidade (análise)](https://www.buildmvpfast.com/blog/linear-aesthetic-tokens-density-keyboard-first-ux-2026) | Corpo 13 px, grade de 4 px, linhas de 32–36 px, raio 8 px, um cromático só em marca/foco/botão principal, paleta de comandos primeiro e atalhos depois | Texto terciário abaixo de WCAG AA (≈3,6:1) |
| [Attio — visões](https://attio.com/help/academy/introduction/views) | Tabela e kanban sobre os mesmos registros; filtros e ordenação; visões salvas e favoritas para a equipe; página de registro com destaques e abas | A configuração infinita da página de registro (cedo demais para o conectar) |
| Airtable (grade e visões) | Grade editável com tipos ricos por coluna; chips de enumeração e de relação; formulário gerado da tabela | Excesso de opções, citado por usuários como curva de aprendizado |
| Notion (bases de dados) | Abrir registro em painel lateral (*peek*) sem perder a lista; propriedades editáveis no lugar | Páginas em branco infinitas; blocos livres |
| Supabase Studio (editor e visualizador de schema) | Diagrama das tabelas com relações, editável a partir do próprio canvas | Linguagem SQL na interface |
| [Geist (Vercel) no Google Fonts](https://fonts.google.com/specimen/Geist) | Família sans + mono feita para interfaces, com o par mono já desenhado | — |

A identidade conectar continua reconhecível pela logo (três cubos, violeta no claro e mostarda no escuro), pelo calor do papel e pela voz mono das partes “de máquina” (identifiers, status, API).

## Comparação e pontos de melhoria

Doze ajustes levam a casca atual à direção escolhida; os cinco primeiros mudam a percepção da plataforma sozinhos e entram na primeira fase.

| # | Ponto | conectar hoje | Nas referências | Melhoria |
| --- | --- | --- | --- | --- |
| 1 | Peso do chrome | Sidebar Graphite escura no tema claro | Sidebar esmaecida, no mesmo tom do canvas | Sidebar clara (um passo abaixo do canvas) no claro; escura só no tema escuro |
| 2 | Tipo | Outfit 16 px, sem números tabulares | 13–14 px, fonte de interface com tabulares | Geist 14 px no corpo, 13 px na grade, Geist Mono na voz de máquina |
| 3 | Densidade | Linhas ~44 px, padding 16 | Linhas 32–36 px, grade 4 px | Linhas de 36 px (compacto 32, confortável 44) com escolha por pessoa |
| 4 | Moldura | Cartão com borda em quase toda tela | Conteúdo direto no canvas; cartão só para bloco real | Telas de dados sem cartão; cartão só em configurações e resumos |
| 5 | Cabeçalho de tabela | Maiúsculas 14 px/700 | Cinza médio, peso 500, caixa normal, com ícone do tipo | Cabeçalho quieto com ícone do tipo da coluna (texto, número, data, relação) |
| 6 | Cromático | Accent no claro, Mustard no escuro | Uma cor de foco/seleção estável entre temas | Violeta nos dois temas (mais claro no escuro); Mustard como destaque de marca, não como *warning* |
| 7 | Ícones | Duotone na sidebar, regular no resto | Menos ícones, menores, um estilo só | Phosphor regular 16 px em tudo; duotone só em ilustrações de estado vazio |
| 8 | Raio e elevação | 4 px; sem sombra | 6–8 px; sombra só no que flutua | 6 px em controles, 8 px em painéis, 12 px em diálogos; sombra suave em popover, menu, diálogo e painel lateral |
| 9 | Rótulos e formatos | Identifier cru como rótulo; data mm/dd/yyyy | Rótulos humanos, formato local | Rótulo = nome do campo; data, número e moeda no formato pt-BR em campos e células |
| 10 | Estados | Texto ou spinner | Vazio com ação, *skeleton*, erro no campo | Componentes de estado vazio, *skeleton* e erro inline, iguais em todas as telas |
| 11 | Status | Badge cheio verde “Publicado” | Ponto colorido + texto, discreto | `Status` = ponto 8 px + texto; cor só no ponto |
| 12 | Home | Lista de links num cartão | Painel com recentes, atalhos e próximos passos | Home do projeto como painel: tabelas com contagens, atividade recente, ações rápidas |

## Fundamentos do design system

Os tokens abaixo são a proposta inicial, para validar no protótipo antes de ir ao código. Vivem como variáveis CSS (`--ui-*`) no `@theme` do Tailwind v4, alimentam o tema daisyUI e são a única fonte de cor, tipo e espaço das telas. Os violetas vêm da própria logo clara (`#5030DE`, `#4323D1`); o mostarda, da logo escura (`#E0AB51`).

**Cor**

| Token | Claro | Escuro | Uso |
| --- | --- | --- | --- |
| `bg` | `#FBFAF7` | `#121311` | Canvas da aplicação |
| `surface` | `#FFFFFF` | `#181917` | Grade, painéis, campos |
| `sidebar` | `#F3F2EE` | `#0E0F0E` | Navegação (recuada) |
| `muted` | `#EEEDE8` | `#222320` | *Hover*, linha selecionada sem foco, chips neutros |
| `border` / `border-strong` | `#E4E2DC` / `#D3D1CA` | `#2A2B28` / `#3A3B37` | Hairlines e contornos de campo |
| `text` / `text-2` / `text-3` | `#1C1D1B` / `#5C5D58` / `#6B6C66` | `#EDECE8` / `#A9AAA4` / `#8A8B85` | Primário, secundário, terciário (todos ≥ 4,5:1 sobre `surface`, bg, sidebar e muted) |
| `accent` / `accent-hover` | `#5030DE` / `#4323D1` | `#8B7CF6` / `#A195F8` | Foco, seleção, ação principal, link |
| `accent-soft` | `#5030DE` a 10% | `#8B7CF6` a 16% | Fundo de seleção, célula ativa |
| `brand` | `#E0AB51` | `#E0AB51` | Destaque de marca: “novo”, onboarding, ilustrações (nunca status; nunca como texto sobre fundo claro, 2,1:1; texto sobre ele = text, 8,2:1) |
| `success` / `warning` / `danger` | `#1C7342` / `#B45309` / `#C53D34` | `#4CBA72` / `#F59E0B` / `#E86B64` | Status; *warning* deixa de ser o mostarda |

**Tipo** — Geist (interface) e Geist Mono (identifiers, códigos, status técnicos), via Google Fonts; números tabulares (`tnum`) na grade e em valores.

| Papel | Tamanho / altura | Peso |
| --- | --- | --- |
| Legenda, rótulo mono | 12 / 16 px | 400–500 |
| Célula da grade, texto secundário | 13 / 20 px | 400 |
| Corpo, campos, botões, navegação | 14 / 20 px | 400; 500 em botões e item ativo |
| Título de seção | 16 / 24 px | 600 |
| Título de página | 20 / 28 px | 600 |
| Destaque de estado vazio, auth | 24 / 32 px | 600 |
| Marketing (landing) | 40–64 px | 500–600, tracking −2% |

**Espaço, forma, elevação e movimento**

| Fundamento | Valores |
| --- | --- |
| Grade | 4 px; espaços 4, 8, 12, 16, 24, 32, 48 |
| Altura de controle | 28 (sm), 32 (md, padrão), 40 (lg); alvo de toque ≥ 44 no mobile |
| Linha da grade | 32 compacto, 36 padrão, 44 confortável |
| Raio | 6 controles, 8 painéis e cartões, 12 diálogos e painel lateral, pill em chips e avatares |
| Elevação | 0 = plano com hairline; 1 = menu/popover (sombra curta e suave + hairline); 2 = diálogo/painel lateral (sombra longa) |
| Foco | Anel de 2 px em `accent`, afastado 2 px; sempre visível no teclado |
| Movimento | 120 ms (*hover*, press), 160 ms (menu, popover), 220 ms (painel, diálogo), 250 ms (transição de página); curva `cubic-bezier(.2,.8,.2,1)`; com *reduced motion*, só *fade* |
| Ícones | Phosphor regular, 16 px em controles e 20 px na navegação |
| Layout | Sidebar 240 px (56 recolhida); topo 48 px; painel lateral 480 px redimensionável; telas de configuração com coluna de 720 px |

## Interações

A regra para toda a revisão: **a pessoa não deve sair do contexto para fazer uma ação pequena**. Editar um valor, abrir um registro, mudar um filtro ou criar uma coluna acontecem no lugar, com resposta em menos de 100 ms na tela e confirmação do servidor em seguida. Tudo cabe na stack atual (Turbo, Stimulus, importmap), sem SPA nem Node.

| Interação | Hoje | Desejada | Como, em Hotwire |
| --- | --- | --- | --- |
| Editar um valor | Abrir modal ou página, salvar, voltar | Duplo clique ou Enter na célula; Esc cancela; Tab vai à próxima | Controller Stimulus de grade (foco, setas, edição) + `PATCH` que devolve Turbo Stream só da célula; valor otimista com reversão no erro |
| Abrir um registro | Navegar para a página do registro | Painel lateral (*peek*) sobre a grade; ↑/↓ troca de registro; link próprio para abrir em página | Turbo Frame `record_panel` com `data-turbo-action="advance"` para a URL acompanhar |
| Criar registro | Página “Novo” com todos os campos | Linha nova no fim da grade ou painel com o formulário; continuar criando com ⌘Enter | Frame + stream que insere a linha; formulário gerado do catálogo |
| Filtrar, ordenar, buscar | Busca e um botão de ordenação | Barra de visão: chips de filtro, ordenação por coluna, busca instantânea, visões salvas em abas | Formulário GET com `auto-submit` (já existe) + `turbo-refresh-method=morph` para manter rolagem e foco |
| Ações em lote | Não há | Seleção por checkbox ou Shift+clique; barra flutuante com editar campo, exportar, apagar | Stimulus de seleção + um endpoint de lote que responde com streams |
| Apagar | Confirmação antes | Imediato, com toast “Desfazer” por 8 s; lixeira | *Soft delete* + stream de restauração; confirmação só para apagar estrutura |
| Navegar | Clique na sidebar | ⌘K para ir a qualquer tabela, registro, pessoa ou ação; atalhos `G` + letra; histórico de recentes | Dialog com Turbo Frame de resultados (busca no servidor por tenant); atalhos num controller global |
| Mudar estrutura | Formulário de atributo + “Publicar” + esperar job | “+” no cabeçalho da grade cria coluna; inspetor lateral edita; progresso ao vivo | Popover com o formulário do campo; Solid Cable + Turbo Streams para o status do job |
| Ver relações | Seletores no formulário | Chips clicáveis na célula; aba “Relacionados” no painel; diagrama do projeto | Combobox com busca no servidor (o picker atual evolui); canvas SVG com pan/zoom em Stimulus |
| Trabalho em equipe | Recarregar para ver mudanças | Linha atualiza sozinha quando outra pessoa edita | `broadcasts_refreshes` + morph (Turbo 8) |
| Trocar de página | Corte seco | Transição curta; sidebar parada; conteúdo desliza | View Transitions do Turbo Drive: `<meta name="view-transition" content="same-origin">` e `data-turbo-visit-direction` ([Turbo Handbook](https://turbo.hotwired.dev/handbook/drive)) |
| Esperar | Spinner | *Skeleton* no formato do conteúdo; prefetch ao passar o mouse | *Skeleton* nos frames *lazy*; prefetch no hover já vem ligado no Turbo 8 (espera 100 ms) |

**Efeitos e canvas, onde valem o custo**

- **Canvas de estrutura** (diagrama das tabelas e relações do projeto): o único canvas que se paga, porque mostra o que hoje só aparece em formulários separados. SVG desenhado no servidor + Stimulus para arrastar, aproximar e selecionar; posições salvas por projeto.
- **Importação**: animação das colunas da planilha se agrupando em tabelas ao aceitar a normalização — explica a transformação em vez de enfeitar.
- **Micro-interações**: célula que pisca de leve ao receber valor de outra pessoa; contador de lote que cresce; arrastar colunas e cartões de kanban (SortableJS em ESM via importmap).
- **Fora**: partículas, 3D, *parallax* e animações de entrada em telas de trabalho. O ASCII animado da landing fica só na landing.

## Arquitetura da biblioteca

A recomendação é **ViewComponent + Lookbook**, em três camadas, com uma regra: telas compõem componentes e só usam utilitários Tailwind de layout (`flex`, `grid`, `gap-*`, larguras). Cor, tipo, borda, raio e estado ficam dentro dos componentes. É também o que o próprio Tailwind recomenda: componente ou partial para reuso entre arquivos, classe CSS própria só para elementos simples ([Tailwind docs](https://tailwindcss.com/docs/styling-with-utility-classes)).

| Camada | O que é | Onde |
| --- | --- | --- |
| 1. Tokens | Variáveis `--ui-*` de cor, tipo, espaço, raio, sombra e movimento, claro e escuro | `app/assets/tailwind/tokens.css` (`@theme`) |
| 2. Classes semânticas | Um elemento, um nome: `ui-button`, `ui-input`, `ui-badge`, `ui-kbd`, com modificadores (`ui-button--primary`, `--sm`) | `app/assets/tailwind/components/*.css` (`@layer components`) |
| 3. Componentes Ruby | Estrutura + comportamento: argumentos tipados, *slots*, controller Stimulus ao lado, testes unitários | `app/components/ui/` (primitivos) e `app/components/` (composições de produto) |
| Documentação | Catálogo vivo com parâmetros editáveis, páginas Markdown de uso e “faça / não faça” | Lookbook em `/lookbook` (só desenvolvimento); previews em `test/components/previews/` |

**Por que ViewComponent.** Mantém ERB (o mesmo idioma das views e do Herb), entrega testes unitários de componente e, nos benchmarks do projeto, renderiza ~2,5× mais rápido que partials; a versão 4 está em suporte de longo prazo e é considerada completa ([viewcomponent.org](https://viewcomponent.org/)). O Phlex é a alternativa séria: tudo em Ruby e um pouco mais rápido, mas troca a linguagem das views inteiras. O Lookbook atende os dois, e também partials ([lookbook.build](https://lookbook.build/)).

**Antes e depois** (botão e campo, como aparecem hoje em várias telas):

```erb
<%# hoje %>
<%= form.label :email, t(".email"), class: "label font-normal" %>
<%= form.email_field :email, required: true, class: "input w-full bg-base-200" %>
<button class="btn btn-sm bg-base-content text-base-100 border-base-content hover:brightness-90">Salvar</button>

<%# com a biblioteca %>
<%= render Ui::Field.new(form, :email, as: :email, required: true) %>
<%= render Ui::Button.new(variant: :primary, size: :sm).with_content(t(".save")) %>
```

```erb
<%# uma tela de dados inteira, composta %>
<%= render Collection::Page.new(model: @schema_model) do |page| %>
  <% page.with_toolbar(views: @views, filters: @filters) %>
  <% page.with_grid(records: @records, columns: @columns, editable: can_update) %>
  <% page.with_panel(record: @record) if @record %>
<% end %>
```

**Regras que acompanham a biblioteca**

- Um componente por conceito, nomeado pelo papel (`Ui::Status`, não `GreenBadge`); variantes como argumentos, nunca classes passadas de fora.
- Todo componente tem preview no Lookbook (estados: padrão, vazio, carregando, erro, desabilitado, escuro) e teste unitário.
- Um teste de lint falha se uma view em `app/views/` usar classes de cor, borda, raio ou tipografia (`bg-*`, `text-*` de cor, `border-*`, `rounded-*`, `btn*`, `card*`).
- daisyUI continua como base dos primitivos durante a migração, mas só dentro de `app/components/`; sair dele de vez fica como decisão posterior.
- A regra atual de `style.md` (“não extrair wrapper genérico de campo”) é revogada; um ADR novo registra a entrada de `view_component` e `lookbook` na stack, como pede o `overview.md`.

## Catálogo de componentes

São cerca de 35 primitivos e 25 composições de produto; os primitivos cobrem todas as telas de hoje, e as composições cobrem também as funcionalidades futuras (importação, visões, kanban, formulário público). A coluna Fase remete ao plano de revisão.

**Micro — primitivos (****`Ui::`****)**

| Grupo | Componentes | Substitui hoje | Fase |
| --- | --- | --- | --- |
| Ação | `Button`, `IconButton`, `ButtonGroup`, `SegmentedControl`, `Link` | `btn` + 5–8 classes em cada tela | 1 |
| Entrada | `Field` (rótulo, ajuda, erro), `Input`, `Textarea`, `Select`, `Checkbox`, `Radio`, `Switch`, `NumberInput` (decimal, moeda), `DateInput` (pt-BR), `FileDrop` | Campos daisyUI soltos, erro só no topo | 1 |
| Escolha | `Combobox` (busca no servidor, múltipla), `Chip` (enumeração com cor, relação) | `record_picker`, `choice_picker`, `relation_picker` | 1 |
| Exibição | `Status` (ponto + texto), `Badge`, `Avatar`, `AvatarStack`, `Kbd`, `Code`, `CopyField`, `Timestamp` (relativo + absoluto no tooltip) | Badges cheios, datas cruas | 1 |
| Camadas | `Tooltip`, `Menu`, `Popover`, `Dialog`, `Drawer`, `Toast` (com Desfazer) | `dialog_controller`, `_modal`, toasts atuais | 1 |
| Navegação | `Tabs`, `Breadcrumb`, `Pagination`, `Stepper` | Parciais de chrome e listagem | 1 |
| Estado | `EmptyState`, `Skeleton`, `Spinner`, `Progress`, `Callout` | Texto solto, spinner daisyUI, alertas no topo | 1 |
| Estrutura | `Card`, `Section`, `Divider`, `DescriptionList` | `card card-border bg-base-200 border-base-content/20` repetido | 1 |

**Macro — composições de produto**

| Composição | O que faz | Fase |
| --- | --- | --- |
| `AppShell` | Sidebar + topo + conteúdo + slot de painel lateral + toasts + paleta | 2 |
| `Sidebar`, `NavSection`, `NavItem` | Navegação recuada, recolhível, com favoritos e contagem | 2 |
| `Topbar` / `PageHeader` | Trilha, título, ações da página sempre no mesmo lugar | 2 |
| `ProjectSwitcher`, `UserMenu` | Troca de projeto e conta, por teclado | 2 |
| `CommandPalette` | ⌘K: ir, criar, buscar registros, ações da tela atual | 2 |
| `Collection::Toolbar` | Abas de visão, chips de filtro, ordenação, busca, densidade, exportar | 3 |
| `DataGrid` | Cabeçalho com ícone de tipo, células por tipo, edição no lugar, seleção, coluna fixa, “+” para coluna nova | 3 |
| `Cell::*` / `Editor::*` | Renderizador e editor por tipo: texto, número, decimal, booleano, data, enumeração, arquivo, relação | 3 |
| `BulkBar` | Barra flutuante de ações em lote | 3 |
| `RecordPanel` | Painel lateral: cabeçalho, campos, Relacionados, Histórico | 3 |
| `RecordForm` | Formulário gerado do catálogo, em grupos, com validação inline | 3 |
| `FieldInspector` | Editar nome, tipo, obrigatório, único, valores de enumeração, relação | 4 |
| `SchemaCanvas` | Diagrama das tabelas do projeto, com relações e seleção | 4 |
| `JobProgress` | Publicação, importação e provisionamento ao vivo | 4 |
| `PermissionMatrix` | Projeto × recurso × ação × escopo, com perfis prontos e modo avançado | 5 |
| `SettingsLayout` | Navegação lateral de configurações + seções | 5 |
| `ActivityFeed` | Auditoria e e-mails como linha do tempo filtrável | 5 |
| `AuthCard` | Login, cadastro, código, senha | 6 |
| `ProvisioningStatus` | Criação do ambiente no portal, por etapas | 6 |
| `ImportWizard` | Envio, mapeamento, normalização, validação, resumo | 7 |
| `TemplatePicker`, `OnboardingChecklist` | Primeiro uso guiado | 7 |
| `KanbanBoard`, `PublicForm` | Visão por etapa e coleta sem conta | 7 |

## Composições de tela

Nove padrões de página cobrem todas as telas atuais e as previstas. Revisar por padrão, e não tela a tela, é o que garante consistência: quando o padrão *Coleção* fica pronto, registros, usuários, grupos, papéis, projetos e organizações mudam juntos.

| Padrão | Anatomia | Telas |
| --- | --- | --- |
| **Coleção** | `PageHeader` + `Collection::Toolbar` + `DataGrid` + `BulkBar` + `RecordPanel` à direita | Registros de cada tabela, usuários, grupos, papéis, projetos, organizações e usuários do admin |
| **Registro** | Cabeçalho com status e ações + campos em duas colunas + abas (Relacionados, Histórico) | Registro em página própria, usuário, grupo, papel, organização (no painel e em tela cheia) |
| **Construtor** | Lista de campos à esquerda + `FieldInspector` à direita + alternância para `SchemaCanvas` | Editor de modelo, catálogo de modelos do projeto |
| **Painel (home)** | Saudação curta + cartões de tabelas com contagem + recentes + próximos passos | Home do tenant, home do projeto, dashboard do portal, home do admin |
| **Configurações** | `SettingsLayout`: navegação lateral + seções em cartão, coluna de 720 px, salvar por seção | Conta, sessões, configurações do tenant e da API, plano, configurações do admin |
| **Atividade** | `ActivityFeed` agrupado por dia + filtros + detalhe no painel lateral | Auditoria e e-mails (tenant e admin) |
| **Assistente** | `Stepper` + passo atual + resumo fixo + navegação Voltar/Continuar | Importação, criação do ambiente, onboarding, convite |
| **Autenticação** | `AuthCard` centrado, lockup acima, uma ação principal, alternativas abaixo | Login, cadastro, código por e-mail, senha, reautenticação (nos três hosts) |
| **Estado** | `EmptyState` ou página de erro com explicação e saída | Proibido (403), não encontrado, erro, primeira tabela vazia |

A landing do portal fica fora destes padrões: é marketing, ganha os novos tokens e tipo, mas mantém o próprio ritmo e motion.

## Visão alvo

A visão alvo original está no canvas [conectar — visão alvo](https://claude.ai/artifact/HRPCVSu2nyqiCKmRxvS2Qn) (resumo: [README](README.md#visão-alvo)): seis telas, com as logos originais e os tokens desta proposta. As telas da V1.0 já construídas prevalecem no código e no [style.md](../../../docs/reference/style.md).

| Tela | O que mostra | Componentes que valida |
| --- | --- | --- |
| Grade de registros · claro | Sidebar recuada, abas de visão, filtros em chips, grade com ícone de tipo, célula em edição, seleção em lote, painel lateral do registro, toast com Desfazer, indicador “ao vivo” | `AppShell`, `Collection::Toolbar`, `DataGrid`, `BulkBar`, `RecordPanel`, `Toast` |
| Grade de registros · escuro | A mesma tela no tema escuro, com a logo escura e o violeta claro | Tokens do tema escuro |
| Editor de estrutura + canvas | Lista de campos, diagrama das tabelas com relações e tabela auxiliar N:N, inspetor do campo de enumeração com contagem por valor | `FieldInspector`, `SchemaCanvas`, `SegmentedControl` |
| Importação de planilha | Etapa “Organizar”: 3 tabelas sugeridas, tipos inferidos com confiança, avisos de qualidade (CPF inválido, datas, “SP” × “São Paulo”), resumo e cópia de segurança | `ImportWizard`, `Stepper`, `Callout` |
| Paleta de comandos ⌘K | Ir para tabela ou visão, abrir registro, ações da tela, atalhos visíveis | `CommandPalette`, `Kbd`, `Dialog` |
| Fundamentos e componentes | Logos nos dois temas, paleta, escala de tipo, raio e elevação, botões, campo com erro, status, chips, toast, skeleton, progresso, estado vazio | Camadas 1 e 2 da biblioteca |

Os dados são fictícios (uma loja de exemplo) e servem só para dar escala real às telas. O protótipo é a referência de aprovação do portão da F0: ajustes de cor, tipo e densidade se fazem nele antes de virar token.

## Plano de revisão

O plano avança por padrão de página, do que todas as telas usam para o que só algumas usam: fundação, primitivos, casca, depois as superfícies. Cada fase fecha num portão verificável e pode ir para `develop` atrás de uma *flag* “nova interface” por conta, como o Linear fez no refresh de 2026, para comparar antes/depois sem quebrar quem usa.

![fases do plano · F0 a F8](diagrams/interface-fases.svg)

Cada seta é um portão: a fase seguinte só começa quando o critério da anterior, listado abaixo, foi checado.

**Fases**

- **F0 — Fundação.** ADR da biblioteca; `view_component` e `lookbook` no Gemfile; tokens claro/escuro; Geist; tema daisyUI remapeado; lint de classes nas views; *flag* da nova interface. *Portão:* Lookbook no ar mostrando os tokens nos dois temas; protótipo da visão alvo aprovado.
- **F1 — Primitivos.** Os ~35 componentes `Ui::` com preview e teste. *Portão:* cada um com os seis estados no Lookbook (padrão, vazio, carregando, erro, desabilitado, escuro), foco visível e rótulo acessível.
- **F2 — Casca.** `AppShell`, sidebar clara, topo, ⌘K, troca de projeto, homes em painel, tela de proibido. *Portão:* navegar por todo o tenant só com teclado; nenhuma tela antiga quebrada dentro da casca nova.
- **F3 — Dados.** Grade, barra de visão, painel de registro, formulário gerado, lote, edição no lugar, atualização ao vivo. *Portão:* editar um valor em até duas interações; abrir, editar e fechar um registro sem sair da lista; system test do fluxo da banca verde.
- **F4 — Estrutura.** Editor de modelo como construtor, inspetor de campo, canvas do projeto, progresso de publicação ao vivo. *Portão:* criar uma tabela com três campos e uma relação sem trocar de página.
- **F5 — Acesso, configuração e atividade.** Usuários, grupos, papéis (matriz com perfis), configurações, conta, auditoria e e-mails. *Portão:* dar a alguém acesso “só aos seus registros” num projeto em menos de um minuto.
- **F6 — Portal, autenticação e admin.** Landing com os novos tokens, telas de auth nos três hosts, dashboard e provisionamento como assistente, telas do admin nos mesmos padrões. *Portão:* cadastro → ambiente pronto sem tela genérica no caminho.
- **F7 — Fluxos novos.** Assistente de importação, templates, onboarding, kanban, formulário público (dependem das decisões de produto do relatório de posicionamento). *Portão:* de uma planilha a uma tabela com dados em menos de 10 minutos.
- **F8 — Polimento.** Transições de página, revisão do tema escuro, mobile, auditoria WCAG 2.2 AA, e-mails e páginas de erro estáticas, remoção da casca antiga e reescrita do `style.md`. *Portão:* nenhuma view com classe de cor ou tipo fora de `app/components/`; *flag* removida.

**Inventário de telas**

| Tela | Host | Padrão | Fase | Mudança principal |
| --- | --- | --- | --- | --- |
| Casca (sidebar, topo, busca, troca de projeto) | tenant, admin, portal | — | F2 | Sidebar clara e recolhível; ⌘K real; ações da página no topo |
| Home do tenant | tenant | Painel | F2 | Recentes, projetos e próximos passos no lugar da lista de links |
| Home do projeto | tenant | Painel | F2 | Cartões de tabelas com contagem e última alteração |
| Proibido, não encontrado | todos | Estado | F2 | Explicação e saída, dentro da casca |
| Lista de registros | tenant | Coleção | F3 | Grade editável, filtros em chips, visões salvas, lote |
| Registro: ver, novo, editar | tenant | Registro | F3 | Painel lateral; formulário em grupos com rótulos humanos e formatos pt-BR |
| Escolha de relação | tenant | — | F3 | `Combobox` com busca e criação rápida |
| Catálogo de modelos | tenant | Construtor | F4 | Lista + canvas do projeto |
| Editor de modelo e atributos | tenant | Construtor | F4 | Campos à esquerda, inspetor à direita, status de publicação ao vivo |
| Projetos: lista, ficha, editar | tenant | Coleção / Registro | F5 | Grade e painel; arquivar (checkpoint 12) |
| Usuários: lista, ficha, criar | tenant, admin | Coleção / Registro | F5 / F6 | Convite (checkpoint 10) no painel; grupos como chips |
| Grupos: lista, ficha, editar | tenant, admin | Coleção / Registro | F5 / F6 | Membros e papéis com `Combobox` múltiplo |
| Papéis: lista, ficha, editar | tenant, admin | Coleção / Registro | F5 / F6 | `PermissionMatrix` com perfis prontos |
| Configurações (API) | tenant | Configurações | F5 | Seções com salvar próprio; exemplos de chamada com `CopyField` |
| Conta, sessões, reautenticação | tenant, admin, portal | Configurações | F5 / F6 | `SettingsLayout` único nos três hosts |
| Auditoria, e-mails | tenant, admin | Atividade | F5 / F6 | Linha do tempo por dia, detalhe no painel |
| Login, código, senha, cadastro, Google | todos | Autenticação | F6 | `AuthCard` único; código com campo de 6 dígitos e colar |
| Landing | portal | — | F6 | Novos tokens e tipo; mensagem do reposicionamento, se aprovado |
| Dashboard, organização, plano | portal | Painel / Assistente | F6 | Provisionamento como etapas ao vivo |
| Home, organizações, configurações do admin | admin | Painel / Coleção / Configurações | F6 | Mesmos padrões do tenant (checkpoint 11) |
| Importação, templates, onboarding | tenant | Assistente | F7 | Novos |
| Kanban, formulário público | tenant | Coleção / — | F7 | Novos |
| E-mails transacionais, páginas de erro estáticas | todos | — | F8 | Tokens e tipo novos |

**Critério de pronto, por tela**

- [ ] Composta só de componentes; sem classe de cor, tipo, borda ou raio na view
- [ ] Estados vazio, carregando e erro desenhados e testados
- [ ] Operada inteira pelo teclado, com foco visível e ordem lógica
- [ ] Contraste AA nos dois temas; alvos ≥ 24 px (WCAG 2.2), ≥ 44 px no mobile
- [ ] Textos em `en` e `pt-BR`; datas, números e moeda no formato do locale
- [ ] Funciona de 375 px a 1440 px
- [ ] Ação principal da tela em no máximo dois cliques a partir da navegação
- [ ] Capturas antes/depois na PR; system test do fluxo atualizado

**Como vamos avançar:** uma PR por padrão ou por tela grande, revisada primeiro no Lookbook e depois na tela real com a *flag* ligada; cada fase começa com uma sessão curta de revisão do protótipo da fase e termina com o portão checado.

## Decisões pendentes e riscos

Seis decisões são suas antes da F0; as três primeiras mudam regras do `style.md` e da stack.

- [ ] **Cromático no escuro:** violeta nos dois temas (recomendado: seleção e foco estáveis) ou manter mostarda no escuro, como hoje e como a logo escura?
- [ ] **Tipo:** Geist (recomendado: tabulares e par mono nativo) ou manter Outfit nos títulos e usar Geist só no corpo?
- [ ] **Stack:** aprovar o ADR de `view_component` + `lookbook` (alternativa: Phlex + Lookbook)?
- [ ] **daisyUI:** manter como base dos primitivos (recomendado na migração) ou trocar por CSS próprio desde a F1?
- [ ] **Publicar:** a casca nova esconde o passo “Publicar” para mudanças aditivas? Depende da decisão de produto do relatório de posicionamento.
- [ ] **Escopo do TCC:** até que fase a revisão precisa chegar para a banca (sugestão: F0–F4, que cobrem o fluxo da banca)?

**Riscos**

- **A grade editável é a peça mais cara** (teclado, foco, edição por tipo, colar do Excel). Mitigação: entregar leitura + seleção + edição de texto/número primeiro, e os outros tipos depois.
- **Duas cascas ao mesmo tempo** durante a migração. Mitigação: a *flag* por conta e um prazo para remover a antiga na F8.
- **Docs canônicos** (`style.md`, `overview.md`) passam a divergir do código até a reescrita. Mitigação: atualizar a seção de cada fase na própria PR, como pede `docs/guides/documentation.md`.
- **Movimento demais.** Mitigação: só as durações e curvas dos tokens; *reduced motion* testado.

## Fontes

Código e docs do repositório (`docs/reference/style.md`, `app/assets/tailwind/`, `public/brand/`, `app/views/`, `app/javascript/controllers/`) e capturas da aplicação rodando localmente em 20/10/2026. Páginas externas abertas:

- [Linear — Behind the latest design refresh (12/mar/2026)](https://linear.app/now/behind-the-latest-design-refresh)
- [Build MVP Fast — The Linear aesthetic, decoded](https://www.buildmvpfast.com/blog/linear-aesthetic-tokens-density-keyboard-first-ux-2026)
- [Attio — Views](https://attio.com/help/academy/introduction/views)
- [Turbo Handbook — Drive (view transitions, prefetch)](https://turbo.hotwired.dev/handbook/drive)
- [Tailwind CSS — Styling with utility classes (reuso)](https://tailwindcss.com/docs/styling-with-utility-classes)
- [ViewComponent](https://viewcomponent.org/)
- [Lookbook](https://lookbook.build/)
- [Geist no Google Fonts](https://fonts.google.com/specimen/Geist)

Airtable, Notion e Supabase Studio entram como referência geral de produto, sem página específica consultada nesta rodada.
