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
| [`brand/full-logo-dark.svg`](./brand/full-logo-dark.svg) | Lockup em superfície escura |
| [`brand/full-logo-dark-monotone.svg`](./brand/full-logo-dark-monotone.svg) | Lockup em superfície escura, um só tom |
| [`brand/logo-light.svg`](./brand/logo-light.svg) | Marca reduzida em claro |
| [`brand/logo-dark.svg`](./brand/logo-dark.svg) | Marca reduzida em escuro |

As duas marcas reduzidas entram **sempre sem fundo** — só o que está no SVG. Favicon, app icon e chrome compacto usam estas duas, nunca um quadrado de cor atrás.

## Wordmark e tipo

- Wordmark: **Cal Sans**, só na logo (já em path nos SVG). Não carregar Cal Sans na interface.
- Interface: **Outfit** 400 / 500 / 700.
- Não reconstruir o nome em HTML/CSS. Usar o SVG.

## Paleta

Par cromático no volante **RYB** (Itten): amarelo-laranja ↔ azul-violeta. Mustard é o amarelo-laranja abaixado; Accent é o azul-violeta complementar. Neutros carregam a superfície: Paper/Graphite no volume, Mustard no destaque, Accent no complemento. Os dois cromáticos nunca em blocos iguais a saturação cheia.

**Graphite** e **Mustard** são marca. **Accent** não é cor de ação.

| | Nome | Hex | Papel na identidade |
| --- | --- | --- | --- |
| marca | Graphite | `#333533` | primário sóbrio |
| marca | Mustard | `#e1a947` | cromático da marca |
| marca | Accent | `#5344f0` | complementar |
| derivado | Ink | `#202120` | texto no claro; campo sobre Mustard |
| derivado | Night | `#0e0f0e` | fundo no escuro |
| derivado | Paper | `#f4f3ef` | fundo no claro; texto no escuro |
| derivado | Paper-2 | `#e9e8e3` | um passo abaixo do Paper |
| derivado | Paper-3 | `#d3d3ce` | linha / divisória no claro |

Mustard não é texto sobre Paper. Texto sobre Mustard = Ink. Texto sobre Accent = Paper.

## Favicon

As marcas reduzidas, sem campo. Claro: [`brand/logo-light.svg`](./brand/logo-light.svg). Escuro: [`brand/logo-dark.svg`](./brand/logo-dark.svg).
