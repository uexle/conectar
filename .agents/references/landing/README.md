# Landing e guia público — direção de design

Direção, referências e canvas do redesenho da landing (onda 8) e da moldura do guia público da API (onda 7, #514). Definidos entre 2026-11-16 e 2026-11-17, antes de qualquer código. A moldura do guia é construída na onda 7 e a landing no fim da onda 8.

**Não é canônico.** Como a [revisão da plataforma](../revision/README.md), esta pasta guarda a análise e o desenho do momento. Em conflito valem o [roadmap](../../../docs/product/roadmap.md) (decisões com data) e o [style.md](../../../docs/reference/style.md). O § Landing do `style.md` continua descrevendo a landing **em produção** até a PR da onda 8 reescrevê-lo a partir da [spec](./spec.md).

| Arquivo | Conteúdo |
| --- | --- |
| [spec.md](./spec.md) | Decisões e valores para a construção: direção, critérios, tokens, secções, hero, janela, jornada, ASCII, preços e rodapé, movimento, qualidade, guia público |
| [target/](./target/) | Pranchetas aprovadas, runtime e capturas |
| Este README | Referências externas, o que observar em cada uma e onde está o canvas |

## Quando usar

- **#514 e #516 (onda 7):** a moldura do guia público (Alternativa 1) e o conteúdo partilhado com o tenant saem da [spec](./spec.md#guia-público) e das pranchetas `GuiaAlt1*`.
- **Onda 8:** a issue da landing usa as pranchetas `Landing*`, `HeroAscii` e `Jornada` como referência de aprovação. A construção acontece depois das homes e da passada de atalhos, então o desenho mostra só as jornadas da V1.0 e pode receber ajustes até lá.

## Canvas

Aprovado pelo dono em 2026-11-17: [conectar — landing e guia](https://claude.ai/artifact/Ln2XyU1X2K2VPCdT1QdTWw) (versão 11), com as páginas Landing, Guia da API e Peças. A página Guia da API ainda guarda a Alternativa 2, só como registro da escolha.

Cópia no repositório: [`target/`](./target/) guarda o fonte de cada prancheta (`Nome.dc.html`), o índice (`canvas.json`) e o runtime mínimo (`support.js`); as logos apontam para `/public/brand/`. Para abrir, sirva a raiz do repo por HTTP:

```bash
python3 -m http.server 8000
```

Depois abra `http://localhost:8000/.agents/references/landing/target/Landing.dc.html` (ou outra prancheta). Props pela URL: `GuiaAlt1.dc.html?props={"tema":"escuro","rota":"erros"}`. As capturas saem do Chrome headless:

```bash
google-chrome --headless=new --hide-scrollbars --window-size=1440,6940 --screenshot=Landing.png http://localhost:8000/.agents/references/landing/target/Landing.dc.html
```

| Prancheta | Captura |
| --- | --- |
| Landing · 1440 · claro | [Landing.png](./target/screenshots/Landing.png) |
| Landing · hero, jornada e API · escuro | [LandingDark.png](./target/screenshots/LandingDark.png) |
| Landing · 375 | [LandingMobile.png](./target/screenshots/LandingMobile.png) |
| Landing · menu mobile | [LandingMobileMenu.png](./target/screenshots/LandingMobileMenu.png) |
| Hero · variantes de ASCII (aprovada a A) | [HeroAscii.png](./target/screenshots/HeroAscii.png) |
| Jornada · scroll real | [Jornada.png](./target/screenshots/Jornada.png) |
| Guia público · claro e escuro | [GuiaAlt1.png](./target/screenshots/GuiaAlt1.png) · [GuiaAlt1-escuro.png](./target/screenshots/GuiaAlt1-escuro.png) |
| Referência no tenant · claro e escuro | [GuiaAlt1Tenant.png](./target/screenshots/GuiaAlt1Tenant.png) · [GuiaAlt1Tenant-escuro.png](./target/screenshots/GuiaAlt1Tenant-escuro.png) |
| Guia público · 375 | [GuiaAlt1Mobile.png](./target/screenshots/GuiaAlt1Mobile.png) |
| Referência no tenant · 375 | [GuiaAlt1TenantMobile.png](./target/screenshots/GuiaAlt1TenantMobile.png) |

![Guia público, tema claro](./target/screenshots/GuiaAlt1.png)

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
