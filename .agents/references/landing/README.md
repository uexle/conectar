# Landing e guia público — direção de design

Direção, referências e canvas do redesenho da landing (onda 8) e da moldura do guia público da API (onda 7, #514). Definidos em 2026-11-16, antes de qualquer código, para servir de base à construção no fim da onda 8.

**Não é canônico.** Como a [revisão da plataforma](../revision/README.md), esta pasta guarda a análise e o desenho do momento. Em conflito valem o [roadmap](../../../docs/product/roadmap.md) (decisões com data) e o [style.md](../../../docs/reference/style.md). O § Landing do `style.md` continua descrevendo a landing **em produção** até a PR da onda 8 reescrevê-lo a partir da [spec](./spec.md).

| Arquivo | Conteúdo |
| --- | --- |
| [spec.md](./spec.md) | Direção, critérios, tokens de marketing, arquitetura da informação, jornada, ASCII, movimento, mobile, guia público e alternativas |
| Este README | Referências externas, o que observar em cada uma e onde está o canvas |

## Quando usar

- **#514 e #516 (onda 7):** a moldura do guia público e a escolha entre as [alternativas do guia](./spec.md#guia-público) saem daqui. O conteúdo é o mesmo nas duas superfícies.
- **Onda 8:** a issue da landing usa o canvas como referência de aprovação. A construção acontece depois das homes e da passada de atalhos, então o desenho apresenta só as jornadas da V1.0 e pode receber ajustes até lá.

## Canvas

Desenho fiel em canvas no claude.ai (desktop 1440 px e mobile 375 px, claro e escuro). Link e export entram nesta pasta quando o desenho for aprovado: `target/Nome.dc.html` e `target/screenshots/Nome.png`, no mesmo formato da [visão alvo](../revision/README.md#abrir-as-telas).

Canvas: [conectar — landing e guia](https://claude.ai/artifact/Ln2XyU1X2K2VPCdT1QdTWw) (2026-11-16, em validação). Páginas Landing, Guia da API e Peças.

## Referências

Avaliadas pelo dono em 2026-11-16. Copiar o **detalhe** indicado, nunca o site inteiro.

| Site | O que observar | Veredito do dono |
| --- | --- | --- |
| [attio.com](https://attio.com) | Mockups de tabelas e registros que mudam de estado conforme o scroll; tema claro e quente | **Adotar**: a reação ao scroll e as animações de produto |
| [linear.app](https://linear.app) | UI real como argumento, contenção, kickers mono, feature como mini-UI | **Adotar**: construção e sofisticação |
| [vercel.com](https://vercel.com) | Grade de hairlines, Geist e Geist Mono no marketing, minimalismo | **Adotar**: sofisticação com pouco |
| [supabase.com](https://supabase.com) | Table editor + API gerada a partir do esquema; identidade clara e simples | **Adotar**: clareza e identidade |
| [resend.com](https://resend.com) | Abas de linguagem no snippet, ritmo de secções | Só o snippet. **Não** os objetos 3D |
| [stripe.com](https://stripe.com) | Código e resultado sincronizados lado a lado | Modelo para grade ↔ JSON |
| [raycast.com](https://raycast.com) | Demo de ⌘K e atalhos visíveis | Para a capacidade "teclado" |
| [charm.sh](https://charm.sh) | — | **Rejeitar**: colorido, rosa, personalidade distante da plataforma |

### Guia da API

| Site | O que observar |
| --- | --- |
| [docs.stripe.com/api](https://docs.stripe.com/api) | Três colunas: navegação, prosa, código fixo à direita |
| [resend.com/docs](https://resend.com/docs) | Começo curto, um passo por página |
| [supabase.com/docs](https://supabase.com/docs) | API gerada por projeto: paralelo direto da referência do tenant |
| [scalar.com](https://scalar.com) | Referência de API moderna, abas de cliente e resposta por código |

### ASCII

O DNA é devtool SaaS sofisticado: ASCII como textura ou diagrama, monocromático e de baixa opacidade, nunca como espetáculo. Catálogo de origem: [performativeUI · ASCII hero art](https://github.com/vorpus/performativeui/blob/main/research/04_ascii_hero_art.md).

| Família | Exemplos | Uso no conectar |
| --- | --- | --- |
| Animação em sequência (typewriter, loader) | [ghostty.org](https://ghostty.org), [pencil.dev](https://www.pencil.dev) | Hero e terminal do guia |
| Caixa e texto mono (box-drawing) | [The Monospace Web](https://owickstrom.github.io/the-monospace-web/), [terminal.shop](https://terminal.shop), [oxide.computer](https://oxide.computer) | Diagrama modelo → tabela → endpoint |
| Wordmark e marcadores em bloco | [opencode.ai](https://opencode.ai) | Só marcadores (`[+]`, `[01]`); o nome continua sendo o SVG |
| Campo de densidade reativo ao ponteiro | [morethanequal.com](https://www.morethanequal.com/), [supermemory.ai](https://supermemory.ai) | Textura do hero, com a reação ao ponteiro contida |
| Easter egg discreto | [vercel.com/workflow](https://vercel.com/workflow) (troca para ASCII com o devtools aberto) | Opcional: saudação ASCII no console |
| 3D e shader | [evervault.com](https://www.evervault.com), [unseen.co](https://2025.unseen.co/) | **Evitar**: pesa e foge da direção |

As variantes de ASCII desenhadas para escolha estão na [spec](./spec.md#ascii).
