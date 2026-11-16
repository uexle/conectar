# Spec de design — landing e guia público

Spec de 2026-11-16 para o canvas e para a construção na onda 8. Fora do que está aqui, valem o [style.md](../../../docs/reference/style.md) e as [decisões do dono](../../../docs/product/roadmap.md#decisões-do-dono). Referências externas e veredito do dono: [README](./README.md).

## Mapa de leitura

| Precisa de | Seção |
| --- | --- |
| O que a landing pode prometer | [Contexto](#contexto) |
| Tom visual e o que é proibido | [Direção](#direção) · [Critérios](#critérios) |
| Cores, tipo, grade | [Tokens](#tokens) |
| Secções da landing, desktop e mobile | [Arquitetura da informação](#arquitetura-da-informação) |
| Demo do produto | [Jornada](#jornada) |
| Textura e diagramas em caracteres | [ASCII](#ascii) |
| Animação, acessibilidade, peso | [Movimento](#movimento) · [Qualidade](#qualidade) |
| Guia da API e as alternativas de moldura | [Guia público](#guia-público) |
| O que desenhar | [Canvas](#canvas) |

## Contexto

- **Quando.** O design é definido agora e aplicado no fim da onda 8, depois das homes e da passada de atalhos. O desenho mostra só o que existe na V1.0 e pode receber ajustes até lá.
- **O que a landing apresenta (V1.0).** Conta e ambiente próprio (senha, código ou Google), um banco isolado por organização, modelagem com relações e publicação, grade e página do registro com anexos, pessoas, grupos e papéis com escopo (`own` / `all`), histórico por registro e atividade, API REST (JWT de 1 h ou Basic, envelope `{ data, meta }`, paginação, rate limit), paleta ⌘K, claro e escuro.
- **O que ela não promete.** Importação de planilha, exportação, OpenAPI, templates, vários ambientes por conta (V1.x ou depois). Nada de logos de clientes, depoimentos ou métricas de uso: ainda não existem e não se inventam.
- **Editorial.** Perfil primário: gestor de operações de PME que vive em planilhas. Secundário: consultor que monta sistemas para clientes; para ele, o banco por organização é o argumento. A API é o segundo pilar, com secção própria, e não o hero ([posicionamento](../revision/posicionamento.md)).
- **Planos.** Test (padrão ao cadastrar) e Standard (em breve), os dois gratuitos.
- **Dados fictícios.** Loja Aurora, os mesmos da [visão alvo](../revision/telas.md): Clientes, Pedidos, Produtos.

## Direção

**Papel e máquina.** O papel quente do app (`bg`) é a base clara e calma. As partes "de máquina" (terminal, código, diagramas, ASCII) ganham voz mono e faixas graphite. A sofisticação vem da contenção, como em Linear e Vercel. O produto real é o argumento, e a página reage ao scroll como em Attio. A identidade fica clara e simples, como em Supabase: a logo, a mostarda rara e o violeta só na interação.

## Critérios

| Proibido | Obrigatório |
| --- | --- |
| Gradiente difuso, blobs, glow, glassmorphism, objetos 3D | Todo visual de produto desenhado com os componentes `Ui::` reais (grade, painel, topo, paleta), não captura nem ilustração |
| Grade de três ícones com título e frase | Cada capacidade mostrada por um mini-componente real |
| Logos, depoimentos, números inventados | Fatos concretos do domínio: JWT 1 h, `{ data, meta }`, `own` / `all`, um banco por organização |
| "Unlock the power", "revolucione", emoji, ✨ | Copy curta, verbo no início, em pt-BR (en paralelo) |
| Scroll-jacking (scroll mais lento, travado, scrub) | Scroll nativo; sticky só para manter o produto à vista |
| Traffic lights do macOS e janela de browser falsa | Janela própria: hairline, raio 12, barra fina com o host do tenant em mono |
| Paleta nova ou cor por secção | Só tokens do `style.md` |

## Tokens

Os tokens `--ui-*` valem integralmente. A landing deixa daisyUI, Outfit e a paleta antiga. As extensões de marketing **só reaproveitam valores que já existem** e entram no `style.md` na PR da onda 8.

| Extensão | Valor | Uso |
| --- | --- | --- |
| Faixa graphite (claro) | fundo `#1C1D1B` (`text` claro), texto `#EDECE8`, hairline `#2A2B28` | Terminal, painel de código, secção API |
| Faixa graphite (escuro) | fundo `#0E0F0E` (`sidebar` escuro), mesmos texto e hairline | Idem |
| Display H1 | Geist 64 / 68 px desktop, 40 / 44 mobile, peso 600, tracking −0,02 em | Hero |
| Título de secção | Geist 40 / 44 desktop, 28 / 32 mobile, peso 600, tracking −0,02 em | Secções |
| Lede | 18 / 28 desktop, 16 / 24 mobile, `text-2` | Abaixo dos títulos |
| Kicker | O kicker mono do `style.md` com numeração: `01 · Modelar` | Secções e capítulos |
| Ritmo | Secção 128 px desktop, 96 tablet, 64 mobile; conteúdo até 1200 px, 12 colunas, gutter 24; lateral 16 px no mobile | — |
| Grade de hairlines | Linhas `border` em colunas e secções, à maneira de Vercel; somem no mobile | Estrutura visível |
| Raio | 8 cartões e mini-componentes; 12 janela do produto | — |
| Mostarda | No máximo um toque por viewport: o ponto do kicker ativo, a célula que acabou de mudar, o selo "Novo" | Assinatura |
| Violeta | Links, foco, seleção dentro da demo. CTA primário é neutro escuro (`text` sobre `bg`), como o botão padrão | Interação |

## Arquitetura da informação

| # | Secção | Desktop (1440) | Mobile (375) |
| --- | --- | --- | --- |
| 0 | Navegação | Lockup, Produto · API · Preços · Docs, Entrar (ghost), Criar conta (neutro). Fixa, hairline ao rolar | Lockup + Criar conta + menu; menu abre em folha cheia |
| 1 | Hero | Kicker, H1, lede, dois CTAs (Criar conta · Ver o guia da API), ASCII de fundo. Abaixo, a janela do produto (grade da Loja Aurora) entrando na dobra | H1, lede, CTAs empilhados; janela recortada mostrando só a grade com 3 colunas |
| 2 | Jornada | Scrollytelling: produto sticky à direita, cinco capítulos à esquerda ([Jornada](#jornada)) | Sem sticky: cada capítulo é um cartão com o seu quadro animado, em sequência vertical |
| 3 | Do registro à API | Lado a lado: linha da grade ↔ `GET` e JSON do mesmo registro; editar a célula atualiza o JSON | Empilhado: grade, depois o JSON |
| 4 | Capacidades | Grade assimétrica de 4 mini-componentes: Papéis e escopo, Histórico do registro, Banco por organização (diagrama ASCII), ⌘K | Carrossel horizontal com snap, ou pilha |
| 5 | Para quem | Dois perfis em texto, sem ícone: dono da planilha e consultor | Pilha |
| 6 | API | Faixa graphite: snippet com abas curl / JS / Python, resposta por código, link para o guia | Abas roláveis, código com scroll horizontal próprio |
| 7 | Preços | Test e Standard lado a lado, limites em lista mono | Pilha |
| 8 | Rodapé | Lockup monotone, colunas Produto · Docs · Conta, tema, idioma | Colunas viram lista |

Hero: H1 numa a duas linhas, sem ponto de exclamação. Propostas para o canvas comparar:

1. **"Os dados da operação, em ordem."** Lede: "Tabelas com relações reais, o acesso certo para cada pessoa, o histórico de cada mudança e uma API pronta. Um banco isolado para cada organização."
2. **"Tabelas com regras. API pronta."** Mesmo lede.

## Jornada

Inspirada no scroll de Attio, sem tomar o scroll da pessoa. Desktop: a janela do produto fica sticky; o capítulo em foco troca o estado dela com uma transição de 220–250 ms; os capítulos também são abas clicáveis (teclado: setas). Cada estado é desenhado com os componentes reais da Loja Aurora.

| Capítulo | Estado da janela | Detalhe que move |
| --- | --- | --- |
| 01 Modelar | Builder: modelo Pedidos ganhando o campo "Cliente" (relação) | Campo entra, canvas mostra a ligação Pedidos → Clientes |
| 02 Publicar | Selo de publicação passando de Rascunho a Publicado | Status e a tabela nascendo |
| 03 Preencher | Grade de Pedidos, uma célula editada | Célula muda, toque mostarda de 1,2 s |
| 04 Conectar | Painel de código: `GET /api/projects/loja/pedidos/42` e resposta 200 | Typewriter curto da resposta |
| 05 Rastrear | Aba Histórico do registro: "Ana editou 1 campo" | Entrada nova aparece no topo |

Mobile: cada capítulo é um cartão com kicker, título, uma frase e o quadro, que roda uma vez ao entrar na tela e pode ser repetido com toque.

## ASCII

Monocromático, em `text-3` com 8–16% de opacidade no claro (ou `text` 12–18% no escuro), atrás do conteúdo e mascarado nas bordas. Nunca atrás de texto corrido. Em Geist Mono, célula 12–16 px. O canvas desenha as quatro variantes no mesmo hero para escolha:

| Variante | Como é | Referência |
| --- | --- | --- |
| A — Campo de densidade | Rampa ` .:-=+*#` com ruído lento; perto do ponteiro a densidade sobe num raio pequeno | morethanequal.com, o "silk" atual refinado |
| B — Esquema | Diagrama em box-drawing (`┌─┐`) modelo → tabela → endpoint, desenhado traço a traço uma vez | The Monospace Web, oxide.computer |
| C — Grade de dados | Malha de `·` com o ritmo de uma tabela; células viram valores (`R$ 1.240,00`, `#42`, `ok`) e voltam, como registros chegando | Agnóstica à logo, ligada ao domínio |
| D — Favo | Cubos isométricos da logo em caracteres, com leve deriva | Opção de marca, escolhida só se não destoar do DNA devtool |

Fora do hero, o ASCII só aparece em micro-uso: kickers numerados, marcadores `[+]`, separadores `──`, loader braille `⠋⠙⠹` no terminal, diagrama do banco por organização. Opcional: saudação ASCII no console do navegador.

## Movimento

- **Entrada por scroll:** fade com 12–16 px de deslocamento, 250 ms, curva do `style.md`, uma vez por elemento. H1 e CTAs nunca começam invisíveis.
- **Mudança de estado do produto:** 220 ms; sticky com troca de estado, sem scrub nem pin com runway.
- **ASCII:** até 30 fps, pausado fora da tela e com a aba oculta.
- **`prefers-reduced-motion`:** ASCII estático, capítulos sem animação (estado final), só fade.
- **Implementação na onda 8:** IntersectionObserver + Stimulus; o GSAP sai se não for mais necessário.

## Qualidade

- WCAG 2.2 AA. O foco visível volta: anel do `style.md`, que hoje a landing remove.
- Claro e escuro pela mesma regra de `data-theme` do app. 375–1440 px sem scroll horizontal da página.
- A demo é `aria-hidden` com uma descrição em texto equivalente. As abas de capítulo e de linguagem são controles reais.
- Peso: sem imagem raster no hero; ASCII em canvas leve; Geist via Google Fonts como no app. Meta LCP < 2,5 s em 4G.

## Guia público

**Conteúdo e moldura separados.** As secções (Começo: token, Bearer e Basic, envelope, paginação, erros, rate limit; Registros: listar, ler, criar, alterar, excluir), os blocos de exemplo curl / JS / Python, a resposta por código e a tabela de campos são um só conteúdo. A página pública usa um modelo fictício; a referência do tenant (#516) usa os modelos publicados do projeto. As duas mostram a mesma informação por construção. Só a moldura muda.

Corpo da página nas duas alternativas, como na decisão "Referência autenticada da API": navegação à esquerda, prosa ao centro, exemplos como peça principal, campos ao lado (abaixo em telas estreitas); chave e exemplo marcam um ao outro.

| | Alternativa 1 — pública alinhada à landing | Alternativa 2 — mesma estrutura, moldura mínima |
| --- | --- | --- |
| Pública | Navegação da landing, papel quente, painel de código na faixa graphite, títulos na escala de marketing reduzida (32 px) | Topo mínimo próprio (lockup, busca ⌘K, Entrar) e corpo idêntico ao da referência do tenant, na tipografia do app |
| Tenant | Dentro da casca (sidebar e topo), componentes `Ui::`, como a prancheta Api | Dentro da casca; o corpo é o mesmo da pública |
| Ganha | Continuidade com a landing; a página pública vende | Uma só peça visual para manter; quem passa do guia para o tenant reconhece a página |
| Custa | Duas molduras e dois tratamentos do painel de código | A pública fica mais "app" que "marketing" |

Mobile nas duas: navegação vira um seletor no topo ("Nesta página"), exemplos antes dos campos, abas de linguagem roláveis, código com scroll horizontal próprio.

## Canvas

Pranchetas, todas com dados da Loja Aurora e copy real em pt-BR:

| Prancheta | Conteúdo |
| --- | --- |
| `Landing` | Página inteira a 1440, claro |
| `LandingDark` | Hero, jornada e API a 1440, escuro |
| `LandingMobile` | Página inteira a 375, claro, com o menu aberto em estado |
| `HeroAscii` | O hero quatro vezes, variantes A–D (interativa: troca de variante) |
| `Jornada` | Os cinco estados da janela (interativa: capítulos) |
| `GuiaAlt1`, `GuiaAlt1Mobile` | Alternativa 1: página pública e referência do tenant, desktop e 375 |
| `GuiaAlt2`, `GuiaAlt2Mobile` | Alternativa 2: idem |

Depois da aprovação: export em `target/` e capturas em `target/screenshots/`, como na [visão alvo](../revision/README.md#abrir-as-telas).
