# Foundations

Identidade **conectar**. Só marca: nome, símbolo, tipo, paleta, variantes de logo. Sem chrome, token daisyUI, botão, alerta ou ícone de interface — isso vive em [ui.md](./ui.md). Manual: [preview.html](./preview.html). Sem Figma.

## Nome

**conectar** — tudo minúsculo, uma palavra.

## Símbolo

Três cubos isométricos (favo), faces preenchidas, sem traço, **sem rotação**, **sem fundo**. Identidade principal = lockup (símbolo + wordmark). Marca reduzida = só o símbolo.

## Variantes

Só estas. Não inventar colorway, campo atrás do símbolo nem outro lockup.

| Arquivo | Uso |
| --- | --- |
| [`brand/full-logo-light.svg`](./brand/full-logo-light.svg) | Lockup em superfície clara |
| [`brand/full-logo-dark.svg`](./brand/full-logo-dark.svg) | Lockup em superfície escura no **tema escuro** |
| [`brand/full-logo-dark-monotone.svg`](./brand/full-logo-dark-monotone.svg) | Lockup em superfície escura no **tema claro** (sidebar Graphite, qualquer fundo escuro) |
| [`brand/logo-light.svg`](./brand/logo-light.svg) | Marca reduzida em claro |
| [`brand/logo-dark.svg`](./brand/logo-dark.svg) | Marca reduzida em escuro |

As duas marcas reduzidas entram **sempre sem fundo** — só o que está no SVG. Favicon, app icon e chrome compacto usam estas duas, nunca um quadrado de cor atrás.

## Wordmark e tipo

- Wordmark: **Cal Sans**, só na logo (já em path nos SVG). Não carregar Cal Sans na interface.
- Interface: **Outfit**. Pesos menores por padrão: **400** no texto, campos e navegação; **500** em títulos, links, botões e chips; **700** só quando o layout indicar explicitamente.
- Não reconstruir o nome em HTML/CSS. Usar o SVG.

## Paleta

Par cromático no volante **RYB** (Itten): amarelo-laranja ↔ azul-violeta. Mustard é o amarelo-laranja abaixado; Accent é o azul-violeta complementar. **Um cromático por tema**, o contrário da superfície (como na logo): Accent no claro, Mustard no escuro. Neutros (Paper, Graphite, Ink, Night) carregam o volume. Os dois cromáticos não convivem na mesma tela.

Uso na casca (botões, foco, estado): [ui.md](./ui.md).

| | Nome | Hex | Papel na identidade |
| --- | --- | --- | --- |
| marca | Graphite | `#333533` | neutro de chrome (sidebar no claro) |
| marca | Mustard | `#e1a947` | cromático do tema escuro |
| marca | Accent | `#5344f0` | cromático do tema claro |
| derivado | Ink | `#202120` | texto no claro; conteúdo sobre Mustard |
| derivado | Night | `#0e0f0e` | fundo no escuro |
| derivado | Paper | `#f4f3ef` | fundo no claro; conteúdo sobre Accent |
| derivado | Paper-2 | `#e9e8e3` | um passo abaixo do Paper |
| derivado | Paper-3 | `#d3d3ce` | linha / divisória no claro |

Mustard não é texto sobre Paper. Texto sobre Mustard = Ink. Texto sobre Accent = Paper.

## Favicon

As marcas reduzidas, sem campo. Claro: [`brand/logo-light.svg`](./brand/logo-light.svg). Escuro: [`brand/logo-dark.svg`](./brand/logo-dark.svg).

Na app o favicon da aba é só [`public/icon.svg`](../../public/icon.svg) (`fill` via `prefers-color-scheme`). Cópias estáticas: [`icon-light.svg`](../../public/icon-light.svg) / [`icon-dark.svg`](../../public/icon-dark.svg), PNG 512 e `apple-touch-icon.png`. Layout: [`_favicons.html.erb`](../../app/views/layouts/_favicons.html.erb). Lockup: [`app/assets/images/brand/`](../../app/assets/images/brand/).
