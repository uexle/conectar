# Landing e guia público — direção de design

Direção e spec do redesenho da landing (onda 8) e da moldura do guia público da API (onda 7, #514). Definidos entre 2026-11-16 e 2026-11-17, antes do código. **Entregue** na V1.0 (#536, #538).

**Não é canônico.** Em conflito valem o [roadmap](../../../docs/product/roadmap.md) e o [style.md](../../../docs/reference/style.md) (§ Landing, guia público). A app viva é a referência visual.

| Arquivo | Conteúdo |
| --- | --- |
| [spec.md](./spec.md) | Decisões e valores da construção: direção, critérios, tokens, secções, hero, jornada, ASCII, guia público |
| Este README | Referências externas e o canvas original |

Canvas aprovado em 2026-11-17: [conectar — landing e guia](https://claude.ai/artifact/Ln2XyU1X2K2VPCdT1QdTWw). O export HTML e as capturas saíram do git depois da entrega.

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

Aprovada a variante A (campo de densidade); parâmetros na [spec](./spec.md#ascii).
