# Foundations

Tema daisyUI. Sem Figma. Manual visual: [preview.html](./preview.html).

## Paleta

Par cromático no volante **RYB** (Itten, 12 matizes): amarelo-laranja ↔ azul-violeta. Mostarda é o amarelo-laranja abaixado; o accent é o azul-violeta energético, não um índigo fechado. Neutros (Graphite / Paper) carregam a tela — 60-30-10: superfície neutra, Mustard nos CTA secondary, accent ~10% (interação + estado). Os dois cromáticos nunca em blocos iguais a saturação cheia.

**Graphite** e **Mustard** são marca. **Accent** é o violeta complementar. O resto é derivado.

| | Nome | Hex | Papel |
| --- | --- | --- | --- |
| marca | Graphite | `#333533` | `primary` (light), `neutral` (sidebar light), `base-300` (dark) |
| marca | Mustard | `#e1a947` | `secondary`, `warning` |
| marca | Accent | `#5344f0` | `accent` — azul-violeta |
| derivado | Ink | `#202120` | `base-content` (light), `base-200` e `neutral` (dark), `primary-content` (dark) |
| derivado | Night | `#0e0f0e` | `base-100` (dark) |
| derivado | Paper | `#f4f3ef` | `base-100` (light), `base-content` (dark) |
| derivado | Paper-2 | `#e9e8e3` | `base-200` (light), `primary` (dark) |
| derivado | Paper-3 | `#d3d3ce` | `base-300` (light) |
| derivado | Mustard-deep | `#c49238` | hover secondary |
| derivado | Error | `#c53d34` / `#e86b64` | `error` — claro / escuro. Superfície de alerta no claro: `#efbcb7` |
| derivado | Success | `#1c7342` / `#4cba72` | `success` — claro / escuro. Superfície de alerta no claro: `#a8d9b7` |
| derivado | Info | `#6b6553` | `info` |

Mustard não é texto sobre Paper nem o botão primário. Texto no secondary = Ink. `accent-content` = Paper.

**Accent (B+C):** interação (foco, toggle) e estado (chip `live`, GET, ponto de saúde). Não é CTA. Alerta de status no claro: superfície `#c0bbef`. **Link:** sem sublinhado, `font-weight: 700`, ícone Hugeicons `arrow-up-right-01` (12px) depois do texto. Light: cor Accent. Dark: Paper `#f4f3ef` — o violeta não tem contraste em Night.

## Marca

Nome **CoNectar** (N medial, sem espaço). Símbolo: favo de três hexágonos ponta-para-cima, cantos redondos, preenchidos, sem traço e **sem rotação** — [`brand/comb.svg`](./brand/comb.svg). Wordmark: **Baloo 2** 700 (Google, OFL). UI: Outfit. Lockup ao lado da letra: favo 28×52 px, wordmark 32 px. Identidade principal = favo + nome; favo sozinho = favicon.

Favicon: quadrado de cor única + favo. Claro: campo Mustard `#e1a947`, favo Ink. Escuro: campo Accent `#5344f0`, favo Paper. Fonte: [`brand/favicon-light.svg`](./brand/favicon-light.svg), [`brand/favicon-dark.svg`](./brand/favicon-dark.svg). App: `/icon.svg` (tema do sistema), `/icon-light.svg`, `/icon-dark.svg`, `/icon.png`, `/icon-dark.png`, `/apple-touch-icon.png`.

| Superfície | Favo | Letra |
| --- | --- | --- |
| Paper | Mustard | Ink |
| fundo escuro (Ink/Night) | Accent | Paper |
| campo Mustard | Ink | Ink |
| campo Accent | Paper | Paper |

No campo cheio da mesma cor do favo, o símbolo inverte (Ink ou Paper) para não sumir.

## Travado

| Token | Valor |
| --- | --- |
| Chrome | Portal: top bar. Tenant e admin: sidebar + top bar |
| Sidebar | Largura fixa. Graphite no light, Ink no dark |
| Conteúdo | Fundo do main **fluido** (preenche o que sobra da sidebar). Miolo `max-w-7xl` (~1280), centrado |
| Densidade | Comfortable (padding 16, `text-base`) |
| Raio | 8px field e box |
| Tema | Light e dark via `prefers-color-scheme` |
| Primary | Sóbrio: Graphite no light; Paper-2 no dark |
| Secondary | Mustard `#e1a947`, texto Ink |
| Terciário | Ghost (Cancel, Back) |
| Tabela CRUD | Zebra leve + hover leve |
| Ícones | [Hugeicons](https://hugeicons.com/) stroke rounded (pacote **free**, MIT). Gem `rails_icons --library=hugeicons`. Sem Pro (solid, bulk, duotone). Sem misturar outro set |
| Accent | Interação + estado (B+C). Foco e toggle no violeta. Chips `live` / GET. Sem CTA violeta |
| Link | Sem underline, negrito, seta diagonal depois. Light: Accent. Dark: Paper |
| Tipo (UI) | Outfit 400 / 500 / 700. Escala Tailwind. `--font-sans` |
| Marca | CoNectar (sem espaço) + favo 0°. Wordmark Baloo 2 700. Lockup 28×52 + 32 px. Cores na tabela acima |

Espaço Tailwind (`4` = 16px). Sombra mínima. Outfit no layout (Google/Bunny). Wordmark não é Outfit.

## Ícones

Sem Node. `bundle add rails_icons` + `rails generate rails_icons:install --library=hugeicons`. No ERB: `<%= icon "home-01" %>`. Catálogo free ~5400, um traço (1.5), cantos redondos. Uso comercial sem atribuição na UI. Pacote Pro (outros estilos) exige licença paga — não usar.
