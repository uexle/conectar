# Estilo

Identidade **conectar** e casca da plataforma. Espécime: [preview.html](./preview.html). Sem Figma.

Fonte única dos SVG: [`public/brand/`](../../public/brand/). Não copiar para `docs/` nem para `app/assets`. Na UI e nas páginas estáticas, apontar para `/brand/…`.

## Nome e símbolo

**conectar** — tudo minúsculo, uma palavra.

Três cubos isométricos (favo), faces preenchidas, sem traço, **sem rotação**, **sem fundo**. Identidade principal = lockup (símbolo + wordmark). Marca reduzida = só o símbolo.

Não inventar colorway, campo atrás do símbolo nem outro lockup. Não reconstruir o nome em HTML/CSS — usar o SVG.

| Arquivo | Uso |
| --- | --- |
| [`/brand/full-logo-light.svg`](../../public/brand/full-logo-light.svg) | Lockup em superfície clara |
| [`/brand/full-logo-dark.svg`](../../public/brand/full-logo-dark.svg) | Lockup em superfície escura no **tema escuro** |
| [`/brand/full-logo-dark-monotone.svg`](../../public/brand/full-logo-dark-monotone.svg) | Lockup em superfície escura no **tema claro** (sidebar Graphite, qualquer fundo escuro) |
| [`/brand/logo-light.svg`](../../public/brand/logo-light.svg) | Marca reduzida em superfície clara |
| [`/brand/logo-dark.svg`](../../public/brand/logo-dark.svg) | Marca reduzida em superfície escura no **tema escuro** |
| [`/brand/logo-dark-monotone.svg`](../../public/brand/logo-dark-monotone.svg) | Marca reduzida em superfície escura no **tema claro** (trilho da sidebar Graphite) |

As marcas reduzidas entram **sempre sem fundo**. Favicon e app icon usam `logo-light` / `logo-dark`. Chrome compacto no Graphite segue o lockup: monotone no claro, Mustard no escuro. Nunca um quadrado de cor atrás.

## Tipo

Wordmark: **Cal Sans**, só na logo (já em path nos SVG). Não carregar Cal Sans na interface.

Interface: **Outfit** via `--font-sans` (Google/Bunny). Peso default **400**. Sem 600. **500** e **700** só quando o layout indicar ênfase.

| Papel | Tamanho | Peso |
| --- | --- | --- |
| Corpo, campos, navegação, botões | 16 px (`text-base`) | 400 |
| Apoio / lede | 18 px (`text-lg`) | 400 |
| Título de secção | 20 px (`text-xl`) | 400 |
| Título de página | 36 px (`text-4xl`); 48 px em `sm+` (`text-5xl`) | 400 |
| Ênfase | o do papel | 500 |
| Destaque | o do papel | 700 |

## Paleta

Par cromático no volante **RYB** (Itten): amarelo-laranja ↔ azul-violeta. Mustard é o amarelo-laranja abaixado; Accent é o azul-violeta complementar. **Um cromático por tema**, o contrário da superfície (como na logo): Accent no claro, Mustard no escuro. Neutros (Paper, Graphite, Ink, Night e os passos Night-2 / Night-3) carregam o volume. Os dois cromáticos não convivem na mesma tela.

| | Nome | Hex | Papel |
| --- | --- | --- | --- |
| marca | Graphite | `#333533` | neutro de chrome (sidebar no claro) |
| marca | Mustard | `#e1a947` | cromático do tema escuro |
| marca | Accent | `#5344f0` | cromático do tema claro |
| derivado | Ink | `#202120` | texto no claro; conteúdo sobre Mustard |
| derivado | Night | `#0e0f0e` | fundo no escuro |
| derivado | Night-2 | `#161716` | blocos e sidebar no escuro |
| derivado | Night-3 | `#1e1f1e` | campos e linha no escuro |
| derivado | Paper | `#f4f3ef` | fundo no claro; conteúdo sobre Accent |
| derivado | Paper-2 | `#e9e8e3` | um passo abaixo do Paper |
| derivado | Paper-3 | `#d3d3ce` | linha / divisória no claro |

Mustard não é texto sobre Paper. Texto sobre Mustard = Ink. Texto sobre Accent = Paper.

## Chrome

daisyUI 5 no tema da paleta. Escala e espaço Tailwind (`4` = 16 px). Sombra mínima. Scrollbars visíveis e finos (trilha vazia). Em superfície Paper, thumb na cor do texto a ~22%. No chrome Graphite / Night-2 (`#chrome-sidebar`, menu de projetos) o thumb é Paper a ~42% — Ink some no Graphite. Neutros no volume; um cromático por tema (~10%): Accent no claro, Mustard no escuro. O cromático **não** é o botão padrão.

| | |
| --- | --- |
| Portal (público) | Top bar |
| Portal autenticado (`/dashboard`) | Sidebar flutuante reutilizável (Graphite no claro, Night-2 no escuro). Desktop (`lg+`): expandida em fluxo, trilho de ícones ao colapsar. Médio (`md`): trilho em fluxo; a marca compacta abre o overlay de largura limitada. Pequeno: navbar com lockup ao centro; o menu abre a sidebar em largura total. Breadcrumbs fixos (ícone de home e, em seguida, a trilha até a tela atual; uma tela da sidebar continua só com o ícone e o nome dela); só o miolo rola. Na sidebar, lockup, seletor, busca e perfil ficam fixos; a lista de itens (depois da busca) rola na vertical se transbordar, numa só coluna, com o scrollbar oculto — expandida, overlay e trilho colapsado. Quando a lista transborda, uma máscara de 1.5rem esbate a borda que ainda tem itens (topo, base ou as duas) na cor da sidebar; sem chevron e sem botão extra. A posição do scroll persiste na sessão; ao abrir a lista ou mudar de tela, o item atual permanece visível |
| Tenant e admin | A mesma sidebar flutuante |
| Seletor de contexto | Slot opcional da sidebar, **entre lockup e busca**, a mesma caixa da busca (`h-10`). Botão com Phosphor `folder` (duotone) e o nome do projeto; com o menu aberto, o ícone passa a `folder-open`. O menu é popover daisyUI na **largura do botão expandido**, fundo da sidebar (`bg-neutral`) e o mesmo anel (`ring-1 ring-base-content/15`). Com muitos projetos: `max-h-60` e o scrollbar fino do chrome Graphite. Clique navega para `/{identifier}`. Trilho colapsado: botão quadrado só com o ícone. O clique expande a sidebar, espera o select ter caixa, e abre o popover. A posição vem do âncora CSS (`inset: unset` + `anchor-size`) — `showPopover()` sem invocador deixa o UA em `inset: 0` e o menu vira a viewport. |
| Sidebar | Graphite no light, Night-2 no dark |
| Secções da sidebar (tenant e admin) | Um hairline (`bg-neutral-content/20`) e um kicker mono (`font-mono text-xs tracking-widest uppercase`, `neutral-content` a ~60%) separam blocos; o kicker **não** leva ícone de item. Hoje **toda** secção é colapsável (`collapsible: true`, aberta por omissão): o kicker é um botão de linha inteira com um caret pequeno à direita, o mesmo desenho do `select` do seletor de projetos (`aria-expanded`, `aria-controls`; vira para a direita quando fechada). O próprio seletor de projetos usa esse mesmo caret, como elemento separado que gira da mesma forma (`aria-expanded` espelhado do popover). A chave `collapsible: false` continua existindo: a secção fica só com o rótulo, sem caret, e os itens sempre visíveis. Disclosure independente (sem accordion). No trilho não há kicker, hairline nem o estado das secções: cada secção colapsável é **um só ícone** (o ícone da secção, `btn-active` se a página actual está nela) e os itens dela não aparecem. Passar o mouse sobre o ícone (com ~70 ms de intenção) abre à direita um **menu** (popover na camada superior, `bg-neutral`, o mesmo anel do menu de projetos) com o nome da secção em kicker mono e os itens (ícone + rótulo); o menu fecha ~160 ms depois de o mouse sair do ícone **e** do menu. Clique (ou Enter/Espaço) fixa o menu aberto até Escape, clique fora ou novo clique; com teclado o foco vai ao primeiro item e as setas percorrem. Os ícones **soltos** (Home, Projects, busca, seletor de projeto, abrir a sidebar, sair) mostram só o **nome** num rótulo no mesmo lugar, sem menu. O cookie `chrome_nav_sections` vale só para a sidebar expandida e o overlay; o trilho nunca o lê nem o grava (ver [behavior.md](../product/behavior.md)). **Home** (e **Projects** no tenant) ficam sempre fora de secção. O portal (`/dashboard`) não tem secções |
| Conteúdo | Fundo do main **fluido**. Portal público (landing): miolo `.landing-shell` `max-w` 90 rem (~1440), alinhado ao stage da demo. Casca autenticada: miolo fluido, sem max-width. Tela padrão autenticada: `max-w-[90rem]` (~1440), centrada; uma tela pode ocupar a casca inteira. Breadcrumbs na largura da casca, sem centrar. Telas de gerenciamento, dashboard do portal, plano, home do admin e a forbidden in-app: coluna `max-w-4xl` centrada |
| Densidade | Comfortable (padding 16, `text-base`) |
| Raio | 4 px padrão (field, box, botão, alerta). Badge e chip: pílula |
| Tema | Light e dark via `prefers-color-scheme`. Conta autenticada pode forçar claro ou escuro (`data-theme`); omissão = sistema |

### Secções da sidebar: onde entra um item novo

Todo item de nav do tenant e do admin, **exceto Home e Projects**, vive numa secção. Quem acrescenta um item escolhe a secção desta tabela; **secção nova só com decisão** (acrescentá-la aqui na mesma PR, com chave, rótulo em `en` e `pt-BR` e ícone duotone de `app/assets/svg/icons/phosphor/duotone/`). A chave `section:` do item do catálogo (`TenantHelper#tenant_nav_catalog`, `StaffHelper#staff_nav_catalog`) aponta para uma chave de `tenant_nav_sections` / `staff_nav_sections`; itens da mesma secção ficam contíguos no catálogo.

| Chave (rótulo en / pt-BR) | O que cabe | Tenant hoje | Admin hoje |
| --- | --- | --- | --- |
| `models` (Models / Modelos) | Modelagem e os destinos dos modelos publicados | Models, modelos publicados | — |
| `platform` (Platform / Plataforma) | O plano de controle em si (só admin) | — | Organizations |
| `access` (Access / Acesso) | Quem entra e o que pode fazer | Users, Groups, Roles | Users, Groups, Roles |
| `activity` (Activity / Atividade) | O que aconteceu: registros somente leitura (e-mails enviados, auditoria) | Emails, Audit | Emails, Audit |
| `settings` (Configuration / Configuração) | Parametrização do ambiente e da pessoa | Settings, Account | Account |

Item sem permissão para a pessoa não aparece, e a secção sem item visível some. O catálogo do portal (`DashboardHelper`) não tem `section:`.

Lockup no chrome: top bar clara → `full-logo-light`. Superfície escura no tema claro (sidebar Graphite) → `full-logo-dark-monotone`. Superfície escura no tema escuro → `full-logo-dark`. Compacto no Graphite → `logo-dark-monotone` no claro, `logo-dark` no escuro, sem fundo.

## Tokens daisyUI

| Token | Light | Dark |
| --- | --- | --- |
| `primary` | Accent | Mustard |
| `primary-content` | Paper | Ink |
| `secondary` | Accent | Mustard |
| `secondary-content` | Paper | Ink |
| `neutral` | Graphite (sidebar) | Night-2 |
| `accent` | Accent | Mustard |
| `accent-content` | Paper | Ink |
| `base-100` | Paper | Night |
| `base-200` | Paper-2 | Night-2 |
| `base-300` | Paper-3 | Night-3 |
| `base-content` | Ink | Paper |
| `warning` | Mustard | Mustard |
| `error` | `#c53d34` | `#e86b64` |
| `success` | `#1c7342` | `#4cba72` |
| `info` | `#5a5b5a` | `#abaca7` |

`primary`, `secondary` e `accent` são a **mesma** cor do tema. Sem par principal/secundário. Warning, error, success e info são status, não o cromático da marca. Info é neutro: muted no claro, Graphite misturado em Paper-3 no escuro.

Hover: escurecimento padrão (`filter: brightness(0.9)`). Sem cor de hover própria.

## Ações, cor do tema, alerta, links

- Padrão (ação principal): preenchido **neutro**. `btn` com `bg-base-content text-base-100` (Ink no claro, Paper no escuro). Sem cromático.
- Secundário: `btn btn-outline` (borda na cor do texto, sem preenchimento, menos contraste).
- Ghost: `btn btn-ghost` (Cancel, menu).
- Cromático: `btn btn-primary` **só quando o layout pedir**. Accent no claro, Mustard no escuro.

A cor do tema = foco, toggle e estado (chip `live`, GET, ponto de saúde). ~10% da tela. Sem Mustard no claro, sem Accent no escuro. Sem cromático no botão por omissão.

Alerta: Error, Success, Warning (Mustard) e Info (neutro). Soft no claro: Error `#efbcb7`, Success `#a8d9b7`, Warning lavagem Mustard, Info Paper-2 `#e9e8e3`. No escuro, lavagem 18% sobre Night. Sem barra lateral de cor cheia. Sem cromático do tema no alerta (Warning usa o token de status Mustard, não o Accent).

**Toast** (flash da plataforma): wrapper daisyUI `toast toast-top toast-center` com `id="toasts"` sempre no DOM (`hidden` até haver `[data-flash]`). Cada mensagem é um `alert` próprio (`alert-soft` + success / error / warning, largura `sm`, `shadow-sm`). Flash keys: `notice` (success), `alert` (error), `warning`. Ícone Phosphor à esquerda (`check-circle` / `warning-circle` / `warning`), texto `text-sm` / 500 sem pontuação final, fechar (`x`) à direita na cor do texto do alerta. Controllers usam `FlashToast` (`toast_notice!` / `toast_alert!` / `toast_warning!`, ou atalhos `toast_created!` etc.). Várias mensagens → vários toasts. Nunca juntar com `to_sentence`, “and”/“e”, nem lista no mesmo alerta. Some sozinho em 5s (pausa no hover); o dismiss não remove o wrapper. Sem cromático.

**Telas de gerenciamento** (conta e futuras secções de configuração): coluna `max-w-4xl` centrada. Cada secção é um `card card-border bg-base-200 border-base-content/20` (Paper-2 no claro, Night-2 no escuro) com título `text-xl` / 400 e o formulário daquela secção. A borda da daisyUI `card-border` usa `base-200` e some no preenchimento — por isso `border-base-content/20` (Ink/Paper a 20%), visível e sutil. Campos e selects usam `bg-base-100` (Paper no claro). No escuro esse token é Night, o fundo da página — a folha de estilo pinta esses `.input`/`.select` com `base-300` (Night-3) para não coincidirem com o canvas. Nome, e-mail e senha partilham **um** cartão e **um** formulário, com um só Guardar (largura cheia abaixo de `sm`, alinhado ao fim a partir daí). A submissão é Turbo Stream: a página não recarrega, o botão entra em loading enquanto o servidor responde, e o toast mostra sucesso ou erro (e-mail conferido na unicidade ao submeter). Senha em branco no mesmo pedido não altera a atual; senha nova exige confirmação e senha atual. Sem `join` de input+botão — abaixo de `sm` o botão não compete com o campo. Select simples (idioma, aparência) fica noutro cartão, submete no `change`, sem botão extra, e também responde com toast. Aparência: `system` (omissão) segue o SO; `light` / `dark` grava na conta e prevalece (`data-theme="conectar"` ou `conectar-dark`). Abaixo de `sm`, idioma e aparência empilham o título sobre o select (`w-full`); de `sm` para cima ficam em linha e o select volta a `w-52`. Settings do tenant: um cartão por secção (a primeira é JWT/Basic; secções futuras empilham no mesmo `gap-8`). Dentro do cartão, cabeçalho (título + lede), lista de linhas com divisória (`label` à esquerda, controlo à direita em qualquer viewport) e Guardar no rodapé da secção (largura cheia abaixo de `sm`, alinhado ao fim a partir daí).

**Link:** sem underline, `font-weight: 500`, Phosphor `arrow-up-right` (regular) depois do texto. Light: Accent. Dark: Mustard.

Tabela: cabeçalho de colunas `text-sm font-bold uppercase` (14 px / 700, um passo abaixo do corpo para o maiúsculo não gritar) no Paper-2 / Night-2 do card (`bg-base-200`), com a cor de texto das linhas (`text-base-content`); linhas no fundo da tela (`bg-base-100`), células um pouco mais baixas (`py-2`) e texto um passo mais quieto (`text-base-content/80`); hover sutil só nas linhas de dados (5% de Ink no `tr`, misturado no Paper para ficar opaco; a célula sticky herda esse fundo com `bg-inherit` — um só hover, sem segunda lavagem). Coluna `id`: a mesma ênfase do cabeçalho (`text-sm font-bold uppercase`) no `th` e no `td`. Inteiro (excepto `id`) e decimal: `text-end tabular-nums` no `th` e no `td`. Enumeração: `badge badge-sm` na cor do valor (`badge-ghost`, ou `badge-soft` + info/success/warning/error/neutral/primary). O catálogo (modelo publicado ou `listed_by types:`) escolhe o tom entre esses tokens; sem hex livre. `primary` no chip é o cromático do tema (Accent no claro, Mustard no escuro). Arquivo: o nome; se for imagem, miniatura `size-8` ao lado (mesmo URL assinado da ficha, escala em CSS). Só a coluna de texto tem largura limitada (`max-w-48`): quebra até 2 linhas (`line-clamp-2`) e trunca o resto (o `title` leva o valor inteiro). As outras células `whitespace-nowrap` — a tabela cresce (`w-max min-w-full`) e o miolo (`overflow-auto`) faz scroll horizontal se a linha não couber. Célula sem valor: — (não é o corpo vazio da tabela). Nunca na linha dos nomes. A borda de baixo do cabeçalho de colunas é a mesma da caixa (`border-base-content/20`). Sem mensagem de vazio: sem registros, o cabeçalho de colunas e o rodapé permanecem, o corpo da tabela fica sem linhas. A linha com ficha é um tab stop (`aria-label` Acessar / Open); Enter, Espaço e o clique fora dos botões abrem a ficha. Não há coluna de ícone Acessar. Editar e Excluir ficam só em ícone (aria-label), preenchimento Paper-2 / Night-2 (`bg-base-200`), contorno `border-base-content/20`, ícone `/40`, hover suave (`bg-base-content/15`) sem virar Ink. Abaixo de `sm`, se os dois existirem, um botão `dots-three-vertical` (`listings.actions`) abre um `dropdown-end` compacto (ícone + rótulo, `bg-base-100`); de `sm` para cima ficam os dois ícones. A coluna dessas ações só entra se alguma linha da página tiver Editar ou Excluir; encolhe ao conteúdo (`w-0` + nowrap) e fica sticky à direita, para o menu continuar visível quando a tabela é mais larga que o card. Sem ações, não há faixa vazia à direita. Essas ações não abrem a ficha. Listagem reutilizável (`listings/_panel`): a mesma caixa das outras secções no preenchimento (`bg-base-200`). Sem `card-border` — a borda de 1 px da daisyUI deixava o Graphite da toolbar um pixel para dentro em relação ao cabeçalho de colunas (Paper-2, a mesma cor do card). A caixa usa `outline outline-1 outline-base-content/20` (o `outline` não entra no fluxo, as duas faixas alinhadas). Miolo da tabela (`bg-base-100`); o rodapé herda o Paper-2 do card. Toolbar (primeiro cabeçalho) `bg-neutral`. Abaixo de `sm` ela quebra: a busca ocupa a primeira linha; filtro, ordenação, redefinir e Novo ficam na seguinte, Novo no fim. O menu de ordenação empilha a direção por baixo do campo. Busca, filtro e ordenação idle nessa barra: Paper-2 (`bg-base-200 text-base-content`) — um passo mais escuro que o Paper, lupa e texto em Ink para não herdarem o Paper da sidebar. No escuro a folha remapeia esses `.input` / `.btn` / `.dropdown` `bg-base-200` para Night-3. Paginação no rodapé Paper-2 usa Paper (`bg-base-100`) no idle; no escuro, Night-3. No hover a borda fica; só o preenchimento vai para o neutro preenchido. Ativo e página atual preenchidos neutros (`bg-base-content text-base-100`). Controles idle da toolbar (filtro/ordenação) e **Novo**: Paper (`bg-base-100` / `bg-base-200`) sobre o Graphite, hover só escurece um pouco (`brightness-90`) — sem virar Ink. Rodapé, de `sm` para cima: intervalo à esquerda (`1–40`), total ao centro (`200 results found` / `200 resultados encontrados`), paginação à direita com botões encostados (`-ml-px` no que não é o primeiro) para uma só borda na junta. Abaixo de `sm` o rodapé empilha e centra intervalo, total e paginação; de `sm` para cima voltam as três colunas (intervalo à esquerda, total ao centro, paginação à direita). Itens inativos usam opacidade, não `btn-disabled`. Telas de listagem preenchem a casca (`content_for :chrome_fill`): o card estica até a base da sidebar (`pb-4` = `bottom-4`); não há scroll na página; o corpo da tabela rola por dentro só quando o conteúdo transborda (`overflow-auto`, sem `scrollbar-gutter`, `table-pin-rows`) e o rodapé da caixa fica sempre visível, alinhado com a sidebar. Paginação: altura travada (`h-8`), sem `overflow-x-auto` (o foco não abre uma barra que desloca o footer). Segundo cabeçalho: colunas do recurso; à esquerda **Acessar** e à direita **Editar** / **Excluir** quando o controller passar o path. Novo e Editar abrem modal daisyUI; Excluir confirma em modal.

## Ícones

[Phosphor](https://phosphoricons.com/) (MIT). Gem `rails_icons --library=phosphor`. Variante padrão: **regular**. Sidebar autenticada: **duotone**. Breadcrumb de home: **fill**, só nesse ícone. Sem misturar outro set. Sem Node.

No ERB: `<%= icon "house" %>`.

No repositório ficam só os ícones em uso, em [`app/assets/svg/icons/phosphor/regular/`](../../app/assets/svg/icons/phosphor/regular/), [`duotone/`](../../app/assets/svg/icons/phosphor/duotone/) e [`fill/`](../../app/assets/svg/icons/phosphor/fill/) — o helper lê o arquivo daquele nome, não o pacote. Ícone novo: baixar o arquivo avulso de [`phosphor-icons/core`](https://github.com/phosphor-icons/core/tree/main/assets/regular) (ou `assets/duotone` / `assets/fill`; o arquivo vem como `nome-duotone.svg` / `nome-fill.svg` e salva-se como `nome.svg`), ou correr `bin/rails generate rails_icons:sync --libraries=phosphor` e guardar só o arquivo novo (`git clean -fd app/assets/svg` descarta o resto). Nome que não existe levanta `Icons::IconNotFound` ao renderizar: cada tela precisa do seu teste.

## Favicon

Marcas reduzidas, sem campo. Na app a aba usa [`/icon.svg`](../../public/icon.svg) (`fill` via `prefers-color-scheme`) quando a aparência é sistema. Se a conta força claro ou escuro, a aba usa a marca reduzida correspondente (`/brand/logo-light.svg` / `/brand/logo-dark.svg`). Layout: [`_favicons.html.erb`](../../app/views/layouts/_favicons.html.erb).

| Arquivo | Uso |
| --- | --- |
| `/icon.svg` | Aba: um desenho, `fill` via `prefers-color-scheme` |
| `/brand/logo-light.svg` / `/brand/logo-dark.svg` | Marcas reduzidas estáticas (fonte da marca) |
| `/icon.png` | Raster claro 512 (o PNG não tem media query) |
| `/icon-dark.png` | Raster escuro 512 |
| `/apple-touch-icon.png` | iOS; marca reduzida clara, sem campo |

PNG e apple-touch ficam em `public/` para PWA e iOS; **não** entram como `rel="icon"` — o Chrome escolhe o PNG 512 e ignora o tema. Não servir o favicon com quadrado de cor atrás.

## Erros não tratados

Páginas estáticas em `public/` (`400`, `404`, `406`, `422`, `500`). Mesmo stack: lockup (`/brand/full-logo-light.svg` / `/brand/full-logo-dark.svg`, **112×32**, sem encolher) + código HTTP grande + título (36 px / 400; 48 px em `sm+`) + lede (18 px / 400) + **Voltar** (preenchido neutro) e **Início** (ghost com Phosphor `arrow-up-right`). Os dois botões têm a mesma caixa que o chrome (32 px, Outfit 16 / 400). Início = `/` no host atual. Voltar = `history.back()` se o referrer for o mesmo origin; senão `/`. Tema do sistema. Copy em `en` e `pt-BR`. Não é a tela de erro tratada da plataforma.

## Componentes ERB

Quando o mesmo markup servir **várias telas**, extrair partial ou layout. Casca compartilhada vira layout; item repetido (toast, prompt+link, lockup) vira partial.

Não extrair: uso único, variação que só existe numa tela, três linhas parecidas, wrapper genérico de campo de formulário. O trecho repetido visível vale mais que um helper que esconde diferenças.

## Direção visual (produto)

A landing do portal (PR #135) **cristalizou** a voz da marca no ecrã: Paper contínuo, Ink quente, chrome Graphite, um cromático por tema, Outfit 400, mono para o que a máquina “imprime”, hairline em vez de sombra, CTA invertido (não cromático). Isto já batia com a casca autenticada; a landing tornou-o explícito e testável. Esta secção fixa a direção e o que **sobe** para a plataforma inteira. Specs de marketing que não entram no app ficam só em [Portal landing](#portal-landing).

### Referências próximas (não copiar tokens)

Família **developer-tool / warm paper** — canvas creme, ink quente, hairlines 1 px, mono em kickers/metadata, display sans em peso baixo, um único voltage cromático, mock do produto no primeiro ecrã. Referências úteis para calibrar (a paleta e o tipo **conectar** continuam os desta folha):

| Referência | O que aproxima | O que **não** importar |
| --- | --- | --- |
| [Style Gallery — Developer Tool](https://style.gallery/library/expression/directions/developer-tool/) | Hairline, mono labels, mock interactivo, CTA invertido (texto↔fundo), accent = live/focus | Inter/Geist genéricos; accent Linear/Clerk |
| Cursor (marketing) | Paper quente, ink quente, hairlines, display ~400, mono metadata | Cursor Orange; tipografia CursorGothic |
| [Stash `DESIGN.md`](https://github.com/Fergana-Labs/stash/blob/main/www/DESIGN.md) | Mono kicker, dots esparsos, escuro só em terminal | Space Grotesk / JetBrains Mono; brand orange |
| Windsurf (marketing) | Canvas warm sand, mono kickers, CTA único como voltage | Mint-aqua; aurora holográfica |

Longe desta família: landings purple-glow, glassmorphism, cards densos com sombra multi-camada, hero com badge flutuante.

### Princípios (toda a plataforma)

1. **Canvas contínuo.** Preferir `base-100` fluido entre zonas irmãs; banda `base-200` só quando a secção é mesmo um bloco (card de settings, toolbar Graphite). Evitar “faixas” decorativas só para separar marketing-like empty states.
2. **Hairline > sombra.** Divisórias e caixas: `border` / `outline` em `base-content/12–20%`. Sem `shadow-lg` no chrome. Listagens já seguem isto (`outline` no panel).
3. **CTA padrão = invertido.** Preenchido `bg-base-content text-base-100`. Cromático (`btn-primary`) só quando o layout pedir. Confirma [Ações](#ações-cor-do-tema-alerta-links).
4. **Cromático ≈ 10%.** Foco, toggle, LED/live, chip de estado — Accent no claro, Mustard no escuro. Nunca os dois na mesma tela.
5. **Mono = voz de máquina.** Kickers de secção, hosts, códigos HTTP, badges técnicos, prompts de terminal: `font-mono`, uppercase ou tracking largo quando for label. Outfit fica para leitura humana (títulos, corpo, botões).
6. **Produto na moldura.** Empty states, demos e teasers de API devem espelhar o chrome real (sidebar Graphite, omnibox, traffic lights opcionais) — não um card genérico de marketing. Pack partilhado demo/docs: `--term-chrome` / `--term-bg` (Graphite no claro, quase-preto no escuro).
7. **Activo = Paper-2 + hairline.** Item seleccionado (passo, nav interna de demo): `bg-base-200` + borda `base-content/16` — sem rail cromático. Reutilizar em steppers e listas densas quando o activo precisar de cartão.
8. **Motion só explica o produto.** Preferir transform/opacity curtos; `prefers-reduced-motion` corta ciclo e scrub. Na **app** autenticada manter anéis de foco teclado; na landing pública o outline de marketing pode ficar omitido (skip continua com caixa border/bg).
9. **Largura de leitura.** Shell / tela padrão `max-w-[90rem]` (~1440) alinhado ao `.landing-shell`. Gestão continua `max-w-4xl`.

### Melhorias a levar da landing → casca (backlog visual, não contrato de URL)

Priorizar quando tocar nessas superfícies — não abrir PR só de polish:

| Onde | Aplicar |
| --- | --- |
| Empty states (dashboard, tenant home, listagens) | Copy curta + moldura que lembre o produto (chrome Graphite ou card Paper-2), não ilustração genérica |
| Superfícies de código / API (settings de access, futuros docs in-app) | Pack `--term-*` ou Graphite inset; typewriter só se for teaser, não em formulários |
| Kickers / labels de máquina | Formalizar `font-mono text-xs tracking-widest uppercase text-base-content/35` onde hoje há label Outfit muted |
| Steppers e “o que falta” (org status, jobs) | Activo = card Paper-2 + hairline (como `.landing-step.is-active`); idle quieto |
| Continuidade de canvas | Evitar `border-t` + banda só para separar blocos irmãos no mesmo host |
| CTAs em viewports apertadas | Um botão primário visível; secundário no menu ou a partir de `lg` (padrão da navbar da landing em `md`–`lg`) |

## Portal landing

Excepções e specs **só** na home pública do portal (`/`). Tokens globais (raio 4 px, Outfit, paleta, botão neutro) e a [direção visual](#direção-visual-produto) mantêm-se; abaixo o que é exclusivo do marketing.

| Papel | Spec |
| --- | --- |
| Display (H1) | `.landing-display`: 40 px / `sm` 60 px (40 evita wrap das duas linhas nowrap ~390), peso 400, tracking `-0.02em` |
| Título de secção | `text-2xl` / `sm:text-3xl` (24 / 30), peso 400 — app continua em `text-xl` |
| Ritmo vertical | `--landing-section-space`: 3 rem (48 px); `lg` 5,5 rem (88 px) |
| How-it-works | Runway via ScrollTrigger end (~1,55× vh desktop e mobile); stage pinado: desktop alinhado ao conteúdo (sem forçar fold `100dvh`); mobile com motion ≈ `100svh − pin-top + section-space`; grid centrado no stage; demo e copy do beat no mesmo frame; shell partilhado `.landing-shell` (`max-w` 90 rem) com hero/nav/pricing/docs/footer; carrossel mobile: slides absolutos (activo no fluxo) — sem faixa flex 4× largura |
| Demo chrome | Top bar no mesmo pack do terminal docs (`--term-chrome`: Graphite `#333533` no claro / `#161616` no escuro); traffic lights macOS + omnibox inset `--term-bg` + hairline; back/forward ghost no tom dim; sidebar Graphite (só hairline à direita; oculta no beat API); `min-h` em `lg` 32 rem (body 24 rem) e flex-fill no stage; raio 4 px; sem shadow-lg; sem tabs Modelo/API; beat API = cliente HTTP simplificado; mobile com inset simétrico sob o pin |
| Passos | Kicker mono (`flow`/`fluxo`) + hairline; idle quieto, corpo oculto; activo: cartão `bg-base-200` + hairline `base-content/16`; `space-y-2`; mobile `<lg`: um por vez com slide horizontal |
| Hero | Superfície `base-100` contínua com a navbar; em `lg+` `min-height: calc(100dvh − 3,5 rem)` com copy centrado (`.landing-hero-main`) e bridge docked no fundo; ASCII fluido Canvas (silk/noise Ink ~12–16%, sem CRT); H1 centrado em duas linhas action (`Model once.` / `Publish REST.`, line2 peso 700); lede/CTA centrados; ponte hairline com ciclo de status + LED `primary` (sem host/GET, sem Graphite grosso); sem watermark; sem segundo lockup; footer: botão ghost “Back to top” / “Voltar ao início” (`/#product`), sem marca |
| Pricing | Ritmo split alinhado ao stage (`lg`: `24rem` \| `1fr`); pad vertical padrão `.landing-section` (`--landing-section-space`); superfície `base-100` contínua (sem banda Paper-2); ASCII `dots` esparso/fluido (glyphs ` ·•○`, silk-like + bloom no pointer, cell 20, alpha ~0.08–0.09; máscara fade topo/base; sem `border-t` para docs); esquerda kicker/título/lede/hairline; direita grelha featured-scale; Test = `bg-base-100` + borda `/25` + footer banda + badge mono; Standard = `bg-base-200` + CTA `btn-ghost` disabled “Available soon”; CTAs centrados; preço `text-3xl tracking-tight`; limites `dt` quieto / `dd` medium; mobile stack |
| Docs teaser | Superfície `base-100` contínua com pricing (sem `border-t`); mesmo split e pad vertical que pricing (`.landing-section`); esquerda kicker/título/lede/hairline + `btn-outline` disabled + `arrow-up-right`; direita terminal (`.landing-docs-term-shell`): no escuro preto/#0d0d0d; no claro Graphite/Night-3 suavizado (`#2a2b2a` + acentos muted) para menos contraste no Paper; titlebar traffic lights + `conectar` / `zsh`; ciclo GET→POST; `aria-hidden`; sem reveal; sem `#demo`; mobile stack |
| Motion | GSAP ScrollTrigger só no scrub how-it-works; hero = mask H1 (≤0,5 s) + ciclo de status (crossfade ~2,8 s) + LED ping; ASCII silk (hero) / dots (pricing) rAF ≤30 fps com pause offscreen; H1/CTA nunca `opacity: 0`; RM e `<1024` → ASCII estático e status sem ciclo animado; pricing = hover lift só no featured + CTA brightness/press (sem reveal); docs terminal = typewriter GET/POST + soft clear via Stimulus + IO (pause offscreen), RM → snapshot POST |
| Foco / navbar | Sem outline de focus na landing (skip = caixa border/bg; alvos `tabindex="-1"` e `.landing-cta` sem ring). Visitante: Criar conta desde `sm`; Entrar desde `sm` excepto `md`–`lg` (só Criar conta junto ao Download); autenticado: Dashboard desde `sm` |

## Front no monolito

Turbo / Stimulus só onde HTML não chega. daisyUI **sem Node** no repo (ESM standalone). Sem webpack, esbuild, React ou Vue. Landing: GSAP vendored via importmap (ver overview). Strings de tela via `t(...)` (`en` e `pt-BR`). Identifiers, rotas e chaves JSON em inglês.
