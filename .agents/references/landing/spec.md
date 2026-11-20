# Spec de design — landing e guia público

Spec aprovada pelo dono em 2026-11-17, junto com o canvas ([README](./README.md#canvas)). Serve à construção da moldura do guia público (#514, #516) e da landing no fim da onda 8. Fora do que está aqui, valem o [style.md](../../../docs/reference/style.md) e as [decisões do dono](../../../docs/product/roadmap.md#decisões-do-dono).

**Fonte da verdade visual:** as pranchetas em [`target/`](./target/) e as capturas em [`target/screenshots/`](./target/screenshots/). Esta spec registra as decisões e os valores que a construção precisa reproduzir. Em conflito entre a spec e a prancheta, vale a spec, e a diferença vira ajuste na PR.

## Mapa de leitura

| Precisa de | Seção |
| --- | --- |
| O que a landing pode prometer | [Contexto](#contexto) |
| Tom visual e o que é proibido | [Direção](#direção) · [Critérios](#critérios) |
| Cores, tipo, grade | [Tokens](#tokens) |
| Secções da landing, desktop e mobile | [Arquitetura da informação](#arquitetura-da-informação) |
| Hero, H1 alternado e cursor | [Hero](#hero) |
| Demo do produto e barra de navegador | [Janela do produto](#janela-do-produto) · [Jornada](#jornada) |
| Textura em caracteres | [ASCII](#ascii) |
| Preços, rodapé, tema e idioma | [Preços e rodapé](#preços-e-rodapé) |
| Animação, acessibilidade, peso | [Movimento](#movimento) · [Qualidade](#qualidade) |
| Guia da API (pública e tenant) | [Guia público](#guia-público) |
| Pranchetas e como construir | [Canvas](#canvas) · [Construção](#construção) |

## Contexto

- **Quando.** O guia público usa a moldura daqui já na onda 7. A landing é construída no fim da onda 8, depois das homes e da passada de atalhos, e mostra só o que existe na V1.0.
- **O que a landing apresenta (V1.0).** Conta e ambiente próprio, um banco isolado por organização, modelagem com relações e publicação, grade e página do registro com anexos, pessoas, grupos e papéis com escopo (`own` / `all`), histórico por registro, API REST (JWT de 1 h ou Basic, envelope `{ data, meta }`, paginação, rate limit), paleta ⌘K, claro e escuro.
- **O que ela não promete.** Importação de planilha, exportação, OpenAPI, templates, vários ambientes por conta. Nada de logos de clientes, depoimentos ou métricas de uso inventados.
- **Editorial.** Perfil primário: gestor de operações de PME que vive em planilhas. Secundário: consultor que monta sistemas para clientes. A API é o segundo pilar, com secção própria ([posicionamento](../revision/posicionamento.md)).
- **Dados fictícios.** Loja Aurora (Clientes, Pedidos, Produtos), como na [visão alvo](../revision/telas.md). A história fecha no pedido `#1041` (Padaria Bom Dia): a célula editada no capítulo 03 é o registro do `GET` no 04 e do histórico no 05.

### Conferir na construção

O canvas usa valores de exemplo que a PR confere contra o código antes de publicar:

| No canvas | Conferir |
| --- | --- |
| Identificadores legíveis `loja` / `pedidos` | Os reais têm sufixo aleatório ([behavior.md](../../../docs/product/behavior.md)). Na página pública ficam os legíveis, porque o modelo é fictício; no tenant, os reais |
| Planos "Teste" e "Padrão", limites 5 projetos, 30 tabelas publicadas, 15 pessoas | Nomes e limites de `Platform::Organization` e `plans.show` |
| Host `lojaaurora.conectar.app` na janela, `exemplo.conectar.app` no guia | Domínio de produção da época |
| Nomes `.sqlite3` no diagrama e "janela de 3 minutos" no rate limit | Tirar da página pública: detalhe de implementação |

## Direção

**Papel e máquina.** O papel quente do app (`bg`) é a base clara e calma. As partes "de máquina" (terminal, código, diagramas, ASCII) ganham voz mono e faixas graphite. A sofisticação vem da contenção (Linear, Vercel), o produto real é o argumento e a página reage ao scroll (Attio). A identidade é clara e simples (Supabase): logo, mostarda rara, violeta só na interação.

## Critérios

| Proibido | Obrigatório |
| --- | --- |
| Gradiente difuso, blobs, glow, glassmorphism, objetos 3D | Produto desenhado com os componentes `Ui::` reais (grade, painel, topo, paleta), não captura nem ilustração |
| Grade de três ícones com título e frase | Cada capacidade mostrada por um mini-componente real |
| Logos, depoimentos, números inventados | Fatos do domínio: JWT 1 h, `{ data, meta }`, `own` / `all`, um banco por organização |
| "Unlock the power", "revolucione", emoji, ✨ | Copy curta, verbo no início, pt-BR (en paralelo) |
| Scroll-jacking (scroll lento, travado, scrub) | Scroll nativo; sticky só para manter o produto à vista |
| Traffic lights do macOS | Barra de navegador própria ([Janela do produto](#janela-do-produto)) |
| Switches segmentados para preferências da página | Botões quadrados com ícone ([Preços e rodapé](#preços-e-rodapé)) |
| Paleta nova ou cor por secção | Só tokens do `style.md` |

## Tokens

Os tokens `--ui-*` valem integralmente. A landing deixa daisyUI, Outfit e a paleta antiga. As extensões de marketing **só reaproveitam valores que já existem** e entram no `style.md` na PR que as construir.

| Extensão | Valor | Uso |
| --- | --- | --- |
| Faixa graphite | Claro: fundo `#1C1D1B`. Escuro: `#0E0F0E`. Texto `#EDECE8`, `text-2` `#A9AAA4`, hairline `#2A2B28`, accent `#8B7CF6` (os do tema escuro) | Painéis de código, secção API, tile do banco por organização, rodapé |
| Display H1 | Geist 64 / 68 desktop, 40 / 44 mobile, peso 600, tracking −0,02 em | Hero |
| Título de secção | Geist 40 / 44 desktop, 28 / 32 mobile, peso 600, tracking −0,02 em | Secções |
| Título do guia | Geist 32 / 40 desktop, 28 / 32 mobile, peso 600 | Página do guia público |
| Lede | 18 / 28 desktop, 16 / 24 mobile, `text-2` | Abaixo dos títulos de secção (o hero não tem lede) |
| Kicker | Kicker mono do `style.md`; numerado nos capítulos (`01 · Modelar`); ponto `brand` 8 px antes do kicker do hero e do guia | — |
| Marcador | `[+]` mono em `text-3` antes de itens de lista técnicos | Listas da API, preços, perfis |
| Contêiner | `max-width` 1248 px (1200 de conteúdo + 24 de cada lado); lateral 16 px no mobile | Todas as secções, navegação, rodapé |
| Grade de hairlines | Bordas `border` à esquerda e à direita do contêiner e entre secções; somem no mobile | Estrutura visível |
| Ritmo | Secção 128 px desktop, 96 tablet, 64 mobile | — |
| Raio | 8 cartões, painéis de código e mini-componentes; 12 a janela do produto; 6 botões | — |
| Mostarda | No máximo um toque por viewport: ponto do kicker, célula que acabou de mudar (1,2 s), selo "Em breve" | Assinatura |
| Violeta | Links, foco, seleção dentro da demo. CTA primário neutro escuro (`text` sobre `bg`) | Interação |

## Arquitetura da informação

| # | Secção | Desktop (1440) | Mobile (375) |
| --- | --- | --- | --- |
| 0 | Navegação | Lockup, Produto · API · Preços · Docs, Entrar (ghost), Criar conta (neutro). 64 px, fixa, hairline inferior | 56 px: lockup + Criar conta (36 px) + menu (44 × 44); menu abre em folha cheia (`LandingMobileMenu`) |
| 1 | Hero | Kicker, H1, subtítulo e CTAs Criar conta (`lg`) · Ver o guia da API →; ASCII à direita; janela do produto entrando na dobra | Kicker, H1, subtítulo e CTAs empilhados em largura total; ASCII em faixa de 170 px; janela compacta com 3 colunas |
| 2 | Jornada | Janela e cinco capítulos fixos juntos durante a rolagem nativa | Capítulos no fluxo, cada um com o seu quadro ([Jornada](#jornada)) |
| 3 | Do registro à API | Lado a lado: linha da grade ↔ `GET` e JSON do mesmo registro; o status do `#1041` alterna enquanto a demo está visível e interagir com o seletor encerra a alternância automática. O JSON acompanha a célula com toque mostarda temporário | Empilhado: grade, seta, JSON |
| 4 | Capacidades | Grade assimétrica 7/5: Papéis e escopo, Histórico do registro, Banco por organização (faixa graphite, diagrama ASCII), ⌘K | Carrossel horizontal com snap e barra discreta |
| 5 | Para quem | Dois perfis em texto com `[+]`, sem ícone | Pilha |
| 6 | API | Faixa graphite: texto e `[+]` à esquerda; pedido com abas curl / JS / Python e resposta 200 / 401 / 403 / 429 à direita; link para o guia | Pilha; código quebra a linha com recuo ([Guia público](#guia-público)) |
| 7 | Preços | Dois cartões separados por 24 px, mesmo desenho | Pilha, 16 px entre cartões |
| 8 | Rodapé | Faixa graphite, lockup monotone, primeira frase do hero, colunas Produto · Docs · Conta, botões de tema e idioma | Colunas em grade de 2, botões no fim |

## Hero

- **Subtítulo:** “Modele seus dados, trabalhe com eles em tabelas e conecte outras ferramentas pela API.”
- **H1:** “Os seus dados, em ordem.” e “Da tabela à API, no mesmo lugar.”
- **Alternância:** na entrada, o cursor escreve o primeiro título. Depois, apaga e escreve o outro enquanto o hero está visível, em ambos os temas. Interagir com o hero encerra a alternância. Sem JS ou com movimento reduzido, o primeiro título aparece completo.
- **Altura reservada:** duas cópias invisíveis dos dois textos reservam a altura; o layout e os CTAs não se movem.
- **Cursor:** barra de 2 px na cor `text`, altura 0,72 em (cap-height), colada à última palavra (não quebra sozinha), pisca a cada 1 s em `steps`.
- **Acessibilidade:** leitores de tela recebem o primeiro título como nome fixo do `h1`. O subtítulo está sempre disponível. Com `prefers-reduced-motion`, o cursor fica fixo.

## Janela do produto

Peça única (`Janela`), reaproveitada no hero, na jornada e na secção do registro. Raio 12, hairline `border`, sem sombra grande.

| Parte | Desktop | Mobile (compacta) |
| --- | --- | --- |
| Barra | 40 px, fundo `sidebar`, hairline inferior; grade de três colunas `1fr · até 560 px · 1fr` | 40 px, só a pílula, centralizada na horizontal e na vertical |
| Navegação | Voltar, avançar, recarregar: ícones Phosphor 16 px em `text-3`, botões de 24 px | Sem navegação |
| Endereço | Pílula de 28 px, fundo `muted`, cadeado 12 px, URL em mono 12 px `text-2`, centralizada, com reticências | Pílula até 240 px com cadeado, só o domínio e recarregar (20 px) à direita |
| Conteúdo | Casca do app (sidebar, topo, grade, painel do registro) | Sem casca: título da tabela, busca, Novo, grade com 3 colunas |

Sem traffic lights. Os estados (grade, modelar, publicar, preencher, conectar, rastrear) estão na prancheta `Janela`.

## Jornada

A partir de 64 rem de largura e 40 rem de altura, a janela e as abas entram no fluxo logo após o título e se fixam juntas no centro da área abaixo da navegação. A rolagem nativa percorre os cinco capítulos antes de soltar o conjunto. Clique ou teclado levam ao trecho do capítulo escolhido e a rolagem continua a partir dali. Com redução de movimento, as abas trocam o capítulo no lugar. Nos capítulos de navegador, a barra permanece fixa e muda só o endereço. No capítulo Conectar, o terminal abre a partir da base sobre o navegador. Ao trocar de capítulo, o terminal se recolhe e revela o navegador no mesmo lugar. As demais trocas de conteúdo usam fade. Ao passar de Publicar para Preencher, o seletor de Estrutura desliza para Dados. Em telas estreitas ou baixas, os cinco quadros seguem no fluxo.

| Capítulo | Estado da janela | Detalhe que move |
| --- | --- | --- |
| 01 Modelar | Builder: modelo Pedidos ganhando o campo "Cliente" (relação) | Campo entra; a ligação Pedidos → Clientes se desenha |
| 02 Publicar | Pílula Publicando → Publicado | Spinner e confirmação na modelagem |
| 03 Preencher | Grade de Pedidos; status do `#1041` muda | Em aberto → Pago e realce breve na célula |
| 04 Conectar | Terminal graphite: `GET …/pedidos/1041` e resposta 200 | Spinner de espera, 200 OK e JSON revelado linha por linha |
| 05 Rastrear | Aba Histórico do registro: "Ana Lima editou 1 campo" | Entrada nova no topo |

Mobile: sem cartão em volta. Cada capítulo é kicker, título e frase no fluxo da página, e o quadro ocupa a largura útil com uma só margem de 16 px. O quadro anima uma vez ao entrar na tela. Sem botão "Repetir". No capítulo 04, o terminal usa sua própria moldura e mostra o comando curl e sua resposta.

## ASCII

**Variante A, campo de densidade**, no hero de todas as larguras. As variantes B (esquema), C (grade de dados) e D (favo) ficam na prancheta `HeroAscii` como referência descartada; o diagrama em box-drawing segue em uso pontual no tile "Banco por organização".

| Parâmetro | Valor |
| --- | --- |
| Rampa | ` .,:;-=+*#` (espaço não desenha) |
| Fonte e célula | Geist Mono 11 px com linha de 13 px no desktop. No mobile, 10 px com linha de 12 px. Largura da célula = largura de `M` |
| Cor | Claro `text-3`, escuro `text`, com opacidade graduada pela densidade |
| Campo | Ondas sobrepostas de densidade atravessam a grade de caracteres |
| Ponteiro | Ondulação local com raio de 170 px e entrada e saída graduais |
| Máscara | Fade superior, inferior e lateral. Desktop: concentrada à direita do título. Mobile: faixa entre os CTAs e a janela |
| Ritmo | Canvas 2D até 30 quadros por segundo, `devicePixelRatio` até 2. Pausa fora da tela e com a aba oculta |
| Reduced motion | Um quadro estático (t fixo), sem ponteiro |

## Preços e rodapé

- **Preços.** Dois cartões com borda `border`, raio 8 e fundo `surface` próprios, separados por 24 px (16 no mobile). Cabeçalho com nome e selo; valor; limites em lista mono com `dt` quieto e `dd` alinhado à direita; `[+]` do que o plano inclui; CTA. O segundo plano tem o selo `brand` "Em breve" e o CTA desabilitado "Ainda não disponível".
- **Rodapé.** Faixa graphite com o lockup `full-logo-dark-monotone.svg`, a primeira frase do hero, colunas Produto (Jornada, API, Preços) · Docs (Guia da API, Autenticação, Erros) · Conta (Entrar, Criar conta), e uma linha final com "— conectar · 2026" e os botões de preferência. A landing e o guia público usam o **mesmo** rodapé.
- **Botões de tema e idioma.** Botões ghost de 32 × 32 px, raio 6, hairline `border`, ícone Phosphor 16 px em `text-2`. Tema: um botão que alterna, com sol no claro e lua no escuro, `aria-label` e tooltip. Idioma: globo com "PT" em mono 11 px ao lado e tooltip "Português · English". No mobile, área de toque de 44 px sem mudar o desenho.

## Movimento

- **Entrada por scroll:** fade com 12–16 px de deslocamento, 250 ms, curva do `style.md`, uma vez por elemento. Os CTAs aparecem de imediato. A primeira janela sobe mais rápido no início da rolagem. A primeira dobra já mostra a barra e parte da grade nas cores do produto.
- **Estado do produto:** 250 ms de fade no conteúdo da janela. A janela muda de estado a cada trecho de rolagem.
- **Colapsáveis:** altura em 220 ms, seta girando junto.
- **`prefers-reduced-motion`:** ASCII estático, capítulos no estado final, H1 instantâneo e janela estática.
- **Implementação:** IntersectionObserver + Stimulus; o GSAP sai.

## Qualidade

- WCAG 2.2 AA. Foco visível com o anel do `style.md`, que a landing atual remove.
- Claro e escuro pela regra de `data-theme` do app. 375–1440 px **sem scroll horizontal da página**: o que é largo rola dentro de um contêiner próprio (abas, carrossel) ou quebra a linha (código no mobile).
- A demo é `aria-hidden`, com descrição em texto equivalente. Abas de capítulo, linguagem e código de resposta são controles reais (`tablist`, `aria-selected`).
- Peso: sem imagem raster no hero; Geist via Google Fonts como no app. Meta LCP < 2,5 s em 4G.

## Guia público

**Decidido: Alternativa 1.** A página pública usa a moldura da landing; a referência do tenant fica dentro da casca do app. **Conteúdo e moldura são separados:** as secções, os exemplos curl / JS / Python, a resposta por código e a tabela de campos são um só conteúdo; a pública usa um modelo fictício e o tenant, os modelos publicados do projeto.

### Corpo (comum)

- **Navegação:** coluna de 232 px com busca ("Buscar no guia" na pública, "Buscar tabela ou rota" no tenant); grupos Começo (Obter um token, Bearer e Basic, Envelope, Paginação, Erros, Rate limit) e Registros (Listar, Ler um, Criar, Alterar, Excluir), com selo do método em mono 11 px (44 × 20, raio 4). No tenant, a seção Registros leva o nome da tabela e há "Outras tabelas".
- **Cabeçalho da rota:** kicker com ponto `brand` (`Registros · Listar`), título, frase. Na pública, uma nota `[+]` diz que o exemplo é fictício.
- **Painel Pedido:** cabeçalho de 44 px numa linha só, rótulo mono "Pedido", seletores Bearer / Basic e curl / JS / Python (28 px visíveis, 44 de toque por pseudo-elemento), botão Copiar. Código mono 13 / 22, padding 12 px vertical e 16 px lateral.
- **Painel Resposta:** abas por código com ponto de status (200 `success`, 4xx `warning`), Copiar, JSON e uma nota no rodapé do painel ("A lista vem em data; a paginação, em meta."). As abas de código rolam quando não cabem (a rota Erros tem seis).
- **Campos do registro:** colapsável. O título é um botão dentro do `h2`, com `aria-expanded` e `aria-controls`, contagem em mono `text-3` e seta de 16 px (fechado: girada para a direita). Aberto por padrão no desktop, fechado no mobile; fechado, a lista sai da ordem de Tab. Cada campo: chave mono 12 px, tipo à direita, regra abaixo. Clicar numa chave marca a linha no exemplo (fundo `accent-soft`, chave em `accent`), e vice-versa.
- **Barras de rolagem:** finas e transparentes; o polegar aparece em `border-strong` no hover, no foco ou durante a rolagem (some 800 ms depois); esmaecimento de 24 px na borda direita só enquanto há conteúdo escondido (`animation-timeline: scroll()`, sem fallback de fade no Firefox).

### Moldura pública (desktop)

- Navegação da landing com "Docs" ativo; contêiner de 1248 px com as hairlines laterais.
- Três colunas: navegação 232 px, exemplos ao centro (padding 40 / 32 / 48 / 40 px, 20 px entre blocos), campos à direita em coluna de 328 px.
- Painéis de código na faixa graphite.
- O rodapé da landing, idêntico. O botão de tema troca o tema do guia inteiro.

### Moldura do tenant (desktop)

- Casca do app: sidebar 240 px, topo de 48 px com a trilha `Loja Aurora / Pedidos / API` e o modo Dados · Estrutura.
- Duas colunas: navegação 232 px e exemplos; campos **abaixo** dos exemplos (decisão D13: abaixo de cerca de 1450 px), separados por hairline com 24 px antes e 24 px depois.
- Painéis em `surface` com hairline, como a prancheta Api da visão alvo.

### Mobile (as duas)

- Topo: na pública, lockup + Criar conta + menu; no tenant, menu + trilha curta + modo.
- Seletor "Nesta página" (`select` de largura total, 44 px) no lugar da navegação.
- Margem lateral de 16 px e 24 px entre blocos. Abertura 16 / 24 na pública e 15 / 24 no tenant; regras dos campos e nota da resposta 14 / 20.
- Painel Pedido: cabeçalho com rótulo e linguagem; Bearer / Basic desce para uma faixa própria, "Autenticação", logo abaixo. Copiar só com ícone (32 px, toque 44).
- **Código sem rolagem horizontal:** as linhas quebram (`white-space: pre-wrap`, `overflow-wrap: anywhere`) com recuo pendente de 2 ch; padding de 12 px.
- Exemplos antes dos campos; campos fechados por padrão.

## Canvas

| Prancheta | Conteúdo |
| --- | --- |
| `Landing` | Página inteira a 1440, claro (interativa: tema, jornada, registro ↔ API, abas da API) |
| `LandingDark` | Hero, jornada e API a 1440, escuro |
| `LandingMobile`, `LandingMobileMenu` | Página inteira a 375 e o menu aberto |
| `HeroAscii` | O hero com as variantes A–D (referência; aprovada a A) |
| `Jornada` | Os cinco estados com o scroll real |
| `GuiaAlt1`, `GuiaAlt1Mobile` | Guia público, desktop e 375 (props `tema`, `rota`) |
| `GuiaAlt1Tenant`, `GuiaAlt1TenantMobile` | Referência no tenant, desktop e 375 |
| `Janela`, `Ascii`, `Guia` | Peças partilhadas pelas pranchetas |

A Alternativa 2 do guia fica só no canvas do claude.ai, como registro da escolha.

## Construção

- **Guia público (#514):** constrói o conteúdo partilhado (secções, exemplos, resposta, campos) e a moldura pública. A referência do tenant (#516) reaproveita o conteúdo dentro da casca. Os componentes novos seguem o [ADR 0009](../../../docs/architecture/decisions/0009-biblioteca-de-componentes.md) e entram no Lookbook.
- **Landing (onda 8):** reescreve `app/views/home/*` e `layouts/portal` com componentes `Ui::` e os de marketing; tira a exceção do lint de classes; reescreve o § Landing do `style.md` a partir desta spec.
- **Onde as duas se tocam:** navegação e rodapé do portal são um componente só, usado na landing e no guia.
