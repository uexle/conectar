# Estilo

Identidade **conectar** e casca da plataforma. Espécime: [preview.html](./preview.html). Sem Figma.

Fonte única dos SVG: [`public/brand/`](../public/brand/). Não copiar para `docs/` nem para `app/assets`. Na UI e nas páginas estáticas, apontar para `/brand/…`.

## Nome e símbolo

**conectar** — tudo minúsculo, uma palavra.

Três cubos isométricos (favo), faces preenchidas, sem traço, **sem rotação**, **sem fundo**. Identidade principal = lockup (símbolo + wordmark). Marca reduzida = só o símbolo.

Não inventar colorway, campo atrás do símbolo nem outro lockup. Não reconstruir o nome em HTML/CSS — usar o SVG.

| Arquivo | Uso |
| --- | --- |
| [`/brand/full-logo-light.svg`](../public/brand/full-logo-light.svg) | Lockup em superfície clara |
| [`/brand/full-logo-dark.svg`](../public/brand/full-logo-dark.svg) | Lockup em superfície escura no **tema escuro** |
| [`/brand/full-logo-dark-monotone.svg`](../public/brand/full-logo-dark-monotone.svg) | Lockup em superfície escura no **tema claro** (sidebar Graphite, qualquer fundo escuro) |
| [`/brand/logo-light.svg`](../public/brand/logo-light.svg) | Marca reduzida em superfície clara |
| [`/brand/logo-dark.svg`](../public/brand/logo-dark.svg) | Marca reduzida em superfície escura no **tema escuro** |
| [`/brand/logo-dark-monotone.svg`](../public/brand/logo-dark-monotone.svg) | Marca reduzida em superfície escura no **tema claro** (trilho da sidebar Graphite) |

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

daisyUI 5 no tema da paleta. Escala e espaço Tailwind (`4` = 16 px). Sombra mínima. Neutros no volume; um cromático por tema (~10%): Accent no claro, Mustard no escuro. O cromático **não** é o botão padrão.

| | |
| --- | --- |
| Portal (público) | Top bar |
| Portal autenticado (`/dashboard`) | Sidebar flutuante reutilizável (Graphite no claro, Night-2 no escuro). Desktop (`lg+`): expandida em fluxo, trilho de ícones ao colapsar. Médio (`md`): trilho em fluxo; a marca compacta abre o overlay de largura limitada. Pequeno: navbar com lockup ao centro; o menu abre a sidebar em largura total. Breadcrumbs fixos (só o ícone de home + a tela atual); só o miolo rola |
| Tenant e admin | A mesma sidebar flutuante |
| Sidebar | Graphite no light, Night-2 no dark |
| Conteúdo | Fundo do main **fluido**. Portal público: miolo `max-w-7xl` (~1280). Casca autenticada: miolo fluido, sem max-width. Tela padrão: `max-w-[90rem]` (~1440), centrada; uma tela pode ocupar a casca inteira. Breadcrumbs na largura da casca, sem centrar. Telas de gerenciamento: coluna `max-w-4xl` centrada |
| Densidade | Comfortable (padding 16, `text-base`) |
| Raio | 4 px padrão (field, box, botão, alerta). Badge e chip: pílula |
| Tema | Light e dark via `prefers-color-scheme`. Conta autenticada pode forçar claro ou escuro (`data-theme`); omissão = sistema |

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

Alerta: Error, Success e Info (neutro). Soft no claro: Error `#efbcb7`, Success `#a8d9b7`, Info Paper-2 `#e9e8e3`. No escuro, lavagem 18% sobre Night. Sem barra lateral de cor cheia. Sem cromático do tema no alerta.

**Toast** (flash da plataforma): wrapper daisyUI `toast toast-top toast-center` com `id="toasts"` sempre no DOM (`hidden` até haver `[data-flash]`). Cada mensagem é um `alert` próprio (`alert-soft` + success ou error, largura `sm`). Várias mensagens → vários toasts. Nunca juntar com `to_sentence`, “and”/“e”, nem lista no mesmo alerta. O fechar (Phosphor `x`) fica sempre na direita da caixa, na cor do texto do alerta (success ou error). Some sozinho em 5s (pausa no hover); o dismiss não remove o wrapper. Sem cromático.

**Telas de gerenciamento** (conta e futuras secções de configuração): coluna `max-w-4xl` centrada. Cada secção é um `card card-border bg-base-200 border-base-content/20` (Paper-2 no claro, Night-2 no escuro) com título `text-xl` / 400 e o formulário daquela secção. A borda da daisyUI `card-border` usa `base-200` e some no preenchimento — por isso `border-base-content/20` (Ink/Paper a 20%), visível e sutil. Campos e selects usam `bg-base-100` (Paper no claro). No escuro esse token é Night, o fundo da página — a folha de estilo pinta esses `.input`/`.select` com `base-300` (Night-3) para não coincidirem com o canvas. Nome, e-mail e senha submetem pelo botão da própria caixa em Turbo Stream: a página não recarrega, o botão entra em loading enquanto o servidor responde, e o toast mostra sucesso ou erro (e-mail conferido na unicidade ao submeter). Select simples (idioma, aparência) submete no `change`, sem botão extra, e também responde com toast. Senha: nova + confirmação na primeira linha; senha atual + botão em `join` na segunda (como o e-mail). Aparência: `system` (omissão) segue o SO; `light` / `dark` grava na conta e prevalece (`data-theme="conectar"` ou `conectar-dark`).

**Link:** sem underline, `font-weight: 500`, Phosphor `arrow-up-right` (regular) depois do texto. Light: Accent. Dark: Mustard.

Tabela: linhas no Paper do canvas (`bg-base-100`); hover no `bg-base-300` do cabeçalho da listagem. O `<thead>` não segue essa regra. Listagem reutilizável (`listings/_panel`): caixa `card card-border bg-base-200 border-base-content/20` (Paper-2, distinta do canvas). Barras de controle (toolbar e paginação) em `bg-base-300`, um passo acima da tabela. Filtro e ordenação no idle usam o mesmo `input` da busca; só quando o valor não é o padrão do modelo ficam preenchidos neutros (cores invertidas) e mostram o critério (na ordenação, também a seta crescente/decrescente). Os menus da toolbar são popover daisyUI (`popover=auto`): um aberto por vez; clique fora fecha; `mt-2` (0.5rem) abaixo do botão, na linha da tabela. Com filtro ativo, um `x` da mesma altura remove só o filtro. Se filtro ou ordenação sair do padrão, **Redefinir** volta os dois ao default (a busca permanece). Toolbar compacta (`btn-sm` / `input-sm`): busca limitada (`w-56`) + filtro + ordenação à esquerda; **Novo** à direita quando a tela passar `new_path`. Paginação `join` centrada; o intervalo permanece à esquerda. Segundo cabeçalho: colunas do recurso; à esquerda **Ver** e à direita **Editar** / **Excluir** quando o controller passar o path. Excluir abre modal daisyUI. Empty state dentro da mesma caixa.

## Ícones

[Phosphor](https://phosphoricons.com/) (MIT). Gem `rails_icons --library=phosphor`. Variante padrão: **regular**. Sidebar autenticada: **duotone**. Breadcrumb de home: **fill**, só nesse ícone. Sem misturar outro set. Sem Node.

No ERB: `<%= icon "house" %>`.

No repositório ficam só os ícones em uso, em [`app/assets/svg/icons/phosphor/regular/`](../app/assets/svg/icons/phosphor/regular/), [`duotone/`](../app/assets/svg/icons/phosphor/duotone/) e [`fill/`](../app/assets/svg/icons/phosphor/fill/) — o helper lê o arquivo daquele nome, não o pacote. Ícone novo: baixar o arquivo avulso de [`phosphor-icons/core`](https://github.com/phosphor-icons/core/tree/main/assets/regular) (ou `assets/duotone` / `assets/fill`; o arquivo vem como `nome-duotone.svg` / `nome-fill.svg` e salva-se como `nome.svg`), ou correr `bin/rails generate rails_icons:sync --libraries=phosphor` e guardar só o arquivo novo (`git clean -fd app/assets/svg` descarta o resto). Nome que não existe levanta `Icons::IconNotFound` ao renderizar: cada tela precisa do seu teste.

## Favicon

Marcas reduzidas, sem campo. Na app a aba usa [`/icon.svg`](../public/icon.svg) (`fill` via `prefers-color-scheme`) quando a aparência é sistema. Se a conta força claro ou escuro, a aba usa a marca reduzida correspondente (`/brand/logo-light.svg` / `/brand/logo-dark.svg`). Layout: [`_favicons.html.erb`](../app/views/layouts/_favicons.html.erb).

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

## Front no monolito

Turbo / Stimulus só onde HTML não chega. daisyUI **sem Node** no repo (ESM standalone). Sem webpack, esbuild, React ou Vue. Strings de tela via `t(...)` (`en` e `pt-BR`). Identifiers, rotas e chaves JSON em inglês.
