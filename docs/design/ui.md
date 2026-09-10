# UI

Casca conectar — chrome, tokens, ações, alerta, tabela, ícones. Marca e paleta: [foundations.md](./foundations.md). Espécime: [preview.html](./preview.html). Sem Figma.

daisyUI 5 no tema da paleta. Outfit via `--font-sans` (Google/Bunny). Escala e espaço Tailwind (`4` = 16 px). Sombra mínima. 60-30-10 na tela: neutros no volume, Mustard no destaque, Accent ~10%.

## Chrome

| | |
| --- | --- |
| Portal | Top bar |
| Tenant e admin | Sidebar 200 px + top bar |
| Sidebar | Graphite no light, Ink no dark |
| Conteúdo | Fundo do main **fluido**. Miolo `max-w-7xl` (~1280), centrado |
| Densidade | Comfortable (padding 16, `text-base`) |
| Raio | 8 px field e box |
| Tema | Light e dark via `prefers-color-scheme` |

Lockup no chrome: SVG de [foundations.md](./foundations.md). Top bar clara → `full-logo-light`. Sidebar escura → `full-logo-dark`. Compacto → `logo-light` / `logo-dark`, sem fundo.

## Tokens daisyUI

| Token | Light | Dark |
| --- | --- | --- |
| `primary` | Graphite | Paper-2 |
| `primary-content` | Paper | Ink |
| `secondary` | Mustard | Mustard |
| `secondary-content` | Ink | Ink |
| `neutral` | Graphite (sidebar) | Ink |
| `accent` | Accent | Accent |
| `accent-content` | Paper | Paper |
| `base-100` | Paper | Night |
| `base-200` | Paper-2 | Ink |
| `base-300` | Paper-3 | Graphite |
| `base-content` | Ink | Paper |
| `warning` | Mustard | Mustard |
| `error` | `#c53d34` | `#e86b64` |
| `success` | `#1c7342` | `#4cba72` |

Hover: escurecimento padrão (`filter: brightness(0.9)`). Sem cor de hover própria. Informativo (copy, não token daisyUI): `#6b6553`.

## Ações

- Primary: Graphite no light, Paper-2 no dark. Sóbrio.
- Secondary: Mustard, texto Ink. CTA.
- Terciário: ghost (Cancel, Back).
- Accent **não** é botão de ação.

## Accent e links

Accent = interação (foco, toggle) e estado (chip `live`, GET, ponto de saúde). ~10% da tela.

Alerta no claro: Error `#efbcb7`, Success `#a8d9b7`, status Accent `#c0bbef`. Sem barra lateral de cor cheia.

**Link:** sem underline, `font-weight: 700`, Hugeicons `arrow-up-right-01` depois do texto. Light: Accent. Dark: Paper — o violeta não lê em Night.

## Tabela

Zebra leve + hover = o mesmo escurecimento padrão.

## Ícones

[Hugeicons](https://hugeicons.com/) stroke rounded, pacote **free** (MIT). Gem `rails_icons --library=hugeicons`. Traço 1.5. Sem Pro (solid, bulk, duotone). Sem misturar outro set. Sem Node.

No ERB: `<%= icon "home-01" %>`.

## Favicon na app

Cópia em `public/`: `/icon.svg` (tema do sistema), `/icon-light.svg`, `/icon-dark.svg`, `/icon.png`, `/icon-dark.png`, `/apple-touch-icon.png`. Origem: marcas reduzidas em [foundations.md](./foundations.md), sem fundo.
