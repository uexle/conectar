# UI

Casca conectar — chrome, tokens, ações, alerta, tabela, ícones. Marca e paleta: [foundations.md](./foundations.md). Espécime: [preview.html](./preview.html). Sem Figma.

daisyUI 5 no tema da paleta. Outfit via `--font-sans` (Google/Bunny). Escala e espaço Tailwind (`4` = 16 px). Sombra mínima. Neutros no volume; um cromático por tema (~10%): Accent no claro, Mustard no escuro.

## Chrome

| | |
| --- | --- |
| Portal | Top bar |
| Tenant e admin | Sidebar 200 px + top bar |
| Sidebar | Graphite no light, Ink no dark |
| Conteúdo | Fundo do main **fluido**. Miolo `max-w-7xl` (~1280), centrado |
| Densidade | Comfortable (padding 16, `text-base`) |
| Raio | 8 px padrão (field, box, botão, alerta). Objeto pequeno: 4 px ou pílula. Badge e chip: pílula |
| Tema | Light e dark via `prefers-color-scheme` |

Lockup no chrome: SVG de [foundations.md](./foundations.md). Top bar clara → `full-logo-light`. Superfície escura no tema claro (sidebar Graphite) → `full-logo-dark-monotone`. Superfície escura no tema escuro → `full-logo-dark`. Compacto → `logo-light` / `logo-dark`, sem fundo.

## Tokens daisyUI

| Token | Light | Dark |
| --- | --- | --- |
| `primary` | Accent | Mustard |
| `primary-content` | Paper | Ink |
| `secondary` | Accent | Mustard |
| `secondary-content` | Paper | Ink |
| `neutral` | Graphite (sidebar) | Ink |
| `accent` | Accent | Mustard |
| `accent-content` | Paper | Ink |
| `base-100` | Paper | Night |
| `base-200` | Paper-2 | Ink |
| `base-300` | Paper-3 | Graphite |
| `base-content` | Ink | Paper |
| `warning` | Mustard | Mustard |
| `error` | `#c53d34` | `#e86b64` |
| `success` | `#1c7342` | `#4cba72` |
| `info` | `#5a5b5a` | `#abaca7` |

`primary`, `secondary` e `accent` são a **mesma** cor do tema. Sem par principal/secundário. Warning, error, success e info são status, não o cromático da marca. Info é neutro: muted no claro, Graphite misturado em Paper-3 no escuro.

Hover: escurecimento padrão (`filter: brightness(0.9)`). Sem cor de hover própria.

## Ações

- Primary: cor do tema (Accent no claro, Mustard no escuro).
- Secondary: a mesma cor. Não há segundo cromático.
- Terciário: ghost (Cancel, Back).

## Cor do tema, interação e links

A cor do tema = botões, foco, toggle e estado (chip `live`, GET, ponto de saúde). ~10% da tela. Claro: Accent. Escuro: Mustard. Sem Mustard no claro, sem Accent no escuro.

Alerta: Error, Success e Info (neutro). Soft no claro: Error `#efbcb7`, Success `#a8d9b7`, Info Paper-2 `#e9e8e3`. No escuro, lavagem 18% sobre Night. Sem barra lateral de cor cheia. Sem cromático do tema no alerta.

**Link:** sem underline, `font-weight: 500`, Hugeicons `arrow-up-right-01` depois do texto. Light: Accent. Dark: Mustard.

Tipo na casca: 400 no texto, campos e navegação; 500 em títulos, links, botões e chips. 700 só quando o layout indicar. Sem 600.

## Tabela

Zebra leve + hover = o mesmo escurecimento padrão.

## Ícones

[Hugeicons](https://hugeicons.com/) stroke rounded, pacote **free** (MIT). Gem `rails_icons --library=hugeicons`. Traço 1.5. Sem Pro (solid, bulk, duotone). Sem misturar outro set. Sem Node.

No ERB: `<%= icon "home-01" %>`.

## Favicon na app

Cópia em `public/`, origem = marcas reduzidas em [foundations.md](./foundations.md), **sem fundo** (sem `bKGD` nos PNG):

| Arquivo | Uso |
| --- | --- |
| `/icon.svg` | Aba: um desenho, `fill` via `prefers-color-scheme` (claro por omissão, Mustard no escuro) |
| `/icon-light.svg` / `/icon-dark.svg` | Marcas reduzidas **estáticas** (cópias da brand) |
| `/icon.png` | Raster claro 512 (o PNG não tem media query; é o par de `icon-light.svg`) |
| `/icon-dark.png` | Raster escuro 512 (par de `icon-dark.svg`) |
| `/apple-touch-icon.png` | iOS; marca reduzida clara, sem campo |

O layout aponta só para `/icon.svg` (CSS `prefers-color-scheme` muda o `fill`). PNG e `icon-light`/`icon-dark` ficam em `public/` para PWA e iOS; **não** entram como `rel="icon"` — o Chrome escolhe o PNG 512 e ignora o tema. [`_favicons.html.erb`](../../app/views/layouts/_favicons.html.erb). Chrome da UI (lockup): `app/assets/images/brand/`. Não servir o favicon com quadrado de cor atrás.

## Erros não tratados

Páginas estáticas em `public/` (`400`, `404`, `406`, `422`, `500`). Mesmo stack: lockup (`full-logo-light` / `full-logo-dark`) + código HTTP grande + título + subtítulo + **Voltar** (primary) e **Início** (ghost com `arrow-up-right-01`). Os dois botões têm a mesma caixa (36 px). Início = `/` no host atual (portal, admin ou tenant). Voltar = `history.back()` se o referrer for o mesmo origin; senão `/`. Tema do sistema. Copy em `en` e `pt-BR`. Não é a tela de erro tratada da plataforma.
