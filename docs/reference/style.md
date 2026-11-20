# Estilo

Identidade oficial do **conectar**, decidida na [revisão da plataforma](../product/roadmap.md#revisão-da-plataforma) (2026-10-21). Espécime: [preview.html](./preview.html). Telas de referência: [visão alvo](../../.agents/references/revision/README.md#visão-alvo). Sem Figma.

Fonte única dos SVG: [`public/brand/`](../../public/brand/). Não copiar para `docs/` nem para `app/assets`. Na UI e nas páginas estáticas, apontar para `/brand/…`.

**Uma folha.** Esta é a única folha de estilo: tela nova ou reescrita usa só os componentes `Ui::` e os tokens daqui, que já estão no CSS (`app/assets/tailwind/ui-tokens.css`; um teste os mantém iguais a esta folha). daisyUI é só a base dos primitivos `Ui::` (dentro de `app/components/`) e da landing, que segue as classes de hoje até o redesenho ([Landing](#landing)); o lint `test/views/ui_class_lint_test.rb` barra cor, borda, raio, tipo e classe daisyUI em qualquer outra view ([ADR 0009](../architecture/decisions/0009-biblioteca-de-componentes.md)). O catálogo dos fundamentos e dos componentes fica em `/lookbook` no portal, só em development.

## Direção

Ferramenta de dados calma: quem usa o conectar passa horas em tabelas e registros, então a interface recua e os dados avançam.

- Neutros quentes e pouco saturados; profundidade por passos de luminosidade (`bg` → `surface` → `muted`), não por sombra.
- Chrome recuado: sidebar um passo abaixo do canvas no claro, poucos ícones e pequenos, hairlines em vez de caixas.
- Densidade de ferramenta: corpo 14 px, grade 13 px, linhas de 36 px, grade de 4 px.
- Um cromático, o violeta da logo, para foco, seleção e link. Status com cores próprias.
- Teclado primeiro: ⌘ K, atalhos visíveis, nada que dependa só de hover. Teclas por tela e reservadas: [keyboard.md](./keyboard.md).
- Movimento curto que mostra de onde veio e para onde foi o que mudou.

A marca continua reconhecível pela logo, pelo calor do papel e pela voz mono das partes "de máquina" (identifiers, status, API).

## Nome e símbolo

**conectar** — tudo minúsculo, uma palavra.

Três cubos isométricos (favo), faces preenchidas, sem traço, **sem rotação**, **sem fundo**. Identidade principal = lockup (símbolo + wordmark). Marca reduzida = só o símbolo.

Não inventar colorway, campo atrás do símbolo nem outro lockup. Não reconstruir o nome em HTML/CSS — usar o SVG.

Em telas com troca de aparência ao vivo, deixe o CSS escolher a imagem pelo `data-theme` e use `prefers-color-scheme` como fallback.

| Arquivo | Uso |
| --- | --- |
| [`/brand/full-logo-light.svg`](../../public/brand/full-logo-light.svg) | Lockup no tema claro (sidebar, topo, auth) |
| [`/brand/full-logo-dark.svg`](../../public/brand/full-logo-dark.svg) | Lockup no tema escuro |
| [`/brand/logo-light.svg`](../../public/brand/logo-light.svg) | Marca reduzida no tema claro (sidebar recolhida, cabeçalho de fluxo) |
| [`/brand/logo-dark.svg`](../../public/brand/logo-dark.svg) | Marca reduzida no tema escuro |
| [`/brand/logo-light-small.svg`](../../public/brand/logo-light-small.svg), [`/brand/logo-dark-small.svg`](../../public/brand/logo-dark-small.svg), [`/brand/logo-dark-monotone-small.svg`](../../public/brand/logo-dark-monotone-small.svg) | Marca reduzida plana, para 32 px ou menos (favicon; a monotone, em superfície escura) |
| [`/brand/full-logo-dark-monotone.svg`](../../public/brand/full-logo-dark-monotone.svg), [`/brand/logo-dark-monotone.svg`](../../public/brand/logo-dark-monotone.svg) | Superfície escura no tema claro. A casca nova não tem; ficam para a landing e para impressos |

Os cubos têm luz da esquerda: face esquerda clara, topo no tom base, direita escura, com um hexágono plano no tom base por trás das faces. Até 32 px a marca é **plana** (três hexágonos, sem faces); acima disso, os cubos.

As marcas reduzidas entram **sempre sem fundo**. Nunca um quadrado de cor atrás.

## Cor

Tokens `--ui-*` (em `ui-tokens.css`; alimentam os utilitários `bg-ui-*`, `text-ui-*` e, com a flag, o tema daisyUI). São a única fonte de cor das telas novas: sem hex nem classe de cor do Tailwind fora deles.

| Token | Claro | Escuro | Uso |
| --- | --- | --- | --- |
| `bg` | `#FBFAF7` | `#121311` | Canvas da aplicação |
| `surface` | `#FFFFFF` | `#181917` | Grade, painéis, campos, cartões |
| `sidebar` | `#F3F2EE` | `#0E0F0E` | Navegação (recuada) |
| `muted` | `#EEEDE8` | `#222320` | Hover, linha marcada sem foco, chip neutro, skeleton |
| `border` | `#E4E2DC` | `#2A2B28` | Hairlines, divisórias, contorno de painel |
| `border-strong` | `#D3D1CA` | `#3A3B37` | Contorno de campo e de controle |
| `text` | `#1C1D1B` | `#EDECE8` | Texto primário |
| `text-2` | `#5C5D58` | `#A9AAA4` | Secundário: rótulos, cabeçalho de coluna, metadado |
| `text-3` | `#6B6C66` | `#8A8B85` | Terciário: contagens, dicas, kickers |
| `accent` | `#5030DE` | `#8B7CF6` | Foco, seleção, link, ação cromática |
| `accent-hover` | `#4323D1` | `#A195F8` | Hover do accent |
| `accent-soft` | `#5030DE` a 10% | `#8B7CF6` a 16% | Fundo de seleção, chip de filtro, célula ativa |
| `on-accent` | `#FFFFFF` | `#0E0F0E` | Texto sobre `accent` |
| `brand` | `#E0AB51` | `#E0AB51` | Destaque de marca: "Novo", onboarding, ilustração |
| `success` | `#1C7342` | `#4CBA72` | Status |
| `warning` | `#B45309` | `#F59E0B` | Status |
| `danger` | `#C53D34` | `#E86B64` | Status, erro, ação destrutiva |
| `graphite` | `#1C1D1B` | `#0E0F0E` | Faixa graphite: fundo dos painéis de código do guia da API. Dentro dela os tokens valem os do tema escuro nos dois temas (`color-scheme: dark`) |

- **Um cromático, o mesmo nos dois temas.** Violeta da logo clara, mais claro no escuro. Cerca de 10% da tela. Não é o botão padrão.
- **Mostarda é marca, não status.** `brand` nunca indica estado nem vira texto sobre fundo claro (2,1:1). Texto sobre `brand` = `text`.
- **Status tem cor própria.** `warning` deixou de ser o mostarda. Valor de enumeração usa um ponto na cor escolhida entre `accent`, `success`, `warning`, `danger` e `text-3`: o catálogo escolhe, sem hex livre.
- **Contraste.** `text`, `text-2` e `text-3` passam de 4,5:1 sobre `bg`, `surface`, `sidebar` e `muted` nos dois temas.

## Tipo

Interface: **Geist**. Voz de máquina (identifiers, códigos HTTP, chaves, kickers, valores técnicos): **Geist Mono**. As duas via Google Fonts. Wordmark em **Cal Sans**, só na logo (já em path nos SVG); não carregar Cal Sans na interface.

Números tabulares (`font-feature-settings: "tnum"`) na grade e em todo valor numérico, moeda e data.

| Papel | Tamanho / altura | Peso |
| --- | --- | --- |
| Kicker mono (rótulo de secção) | 11 / 16 px, maiúsculas, tracking 0,06 em | 400–500 |
| Legenda, rótulo mono | 12 / 16 px | 400–500 |
| Célula da grade, texto secundário, rótulo de campo | 13 / 20 px | 400 |
| Corpo, campos, botões, navegação | 14 / 20 px | 400; 500 em botão e item ativo |
| Título de secção | 16 / 24 px | 600 |
| Título de página | 20 / 28 px | 600 |
| Destaque de estado vazio, auth | 24 / 32 px | 600 |
| Marketing (landing) | 40–64 px | 500–600, tracking −2% |

Rótulo é o nome do campo, nunca o identifier cru. Data, número e moeda no formato do locale (`18/10/2026`, `R$ 1.240,00` em `pt-BR`).

## Espaço, forma, camada e movimento

| Fundamento | Valores |
| --- | --- |
| Grade | 4 px; espaços 4, 8, 12, 16, 24, 32, 48 |
| Altura de controle | 28 (sm), 32 (md, padrão), 40 (lg); alvo de toque ≥ 44 × 44 no mobile para controles independentes (`Ui::Base::TOUCH_TARGET`). Abaixo de `sm`, o controle com rótulo que cresce para 44 px ganha 16 px laterais (`TOUCH_PADDING`; 12 px nas opções do `Ui::SegmentedControl`, dentro do trilho). O que mantém 32 px visíveis (ferramenta do topo, pílula sobre o diagrama) leva a área de 44 px num pseudo-elemento (`INSET_TOUCH_TARGET`; no botão, `inset_touch: true`). Links em frases e ações internas da grade que seguem a densidade escolhida têm áreas próprias, conforme o mínimo e o espaçamento do WCAG 2.2 AA |
| Linha da grade | 32 compacto, 36 padrão, 44 confortável (escolha da pessoa) |
| Raio | 4 kbd e skeleton; 6 controles; 8 painéis, cartões, menus e toast; 12 diálogos e painel lateral; pílula em chips e avatares |
| Camada 0 | Plano, com hairline `border` |
| Camada 1 (menu, popover) | Hairline + `0 4px 12px rgba(28,29,27,.08)` (escuro: `rgba(0,0,0,.45)`) |
| Camada 2 (diálogo, painel lateral, toast) | Hairline + `0 16px 40px rgba(28,29,27,.14)` (escuro: `rgba(0,0,0,.55)`) |
| Véu (atrás de diálogo e painel lateral) | `rgba(28,29,27,.28)` (escuro: `rgba(0,0,0,.5)`), token `--ui-veil`; a meia força sobre topo e página enquanto `G` espera a letra (`AppShell::GO_VEIL`) |
| Foco | Anel de 2 px em `accent`, afastado 2 px; sempre visível com teclado. Nos botões, links e abas o clique do mouse não o mostra (`:focus-visible`); nos campos de texto (`Input`, `Textarea`, `Select`, `NumberInput`, `DateInput`) o navegador também o mostra ao clicar, e isso é aceito |
| Movimento | 120 ms hover e press; 160 ms menu e popover; 220 ms painel e diálogo; 250 ms troca de página; curva `cubic-bezier(.2,.8,.2,1)`. Com `prefers-reduced-motion`, só fade. Toque por tecla: o alvo escurece em opacidade por 150 ms (`[data-key-pressed]`), nunca com o anel de foco, porque a tecla não move o foco, nenhum com `prefers-reduced-motion` |
| Layout | Sidebar 240 px (56 recolhida); topo 48 px; painel lateral, navegação de secções e largura de página por viewport nas tabelas de [Painéis, diálogos e faixas](#painéis-diálogos-e-faixas) (constantes em `AppShell`) |

Cartão só para bloco real (configurações, resumos). Tela de dados fica direto no canvas.

### Movimento da casca

Troca de página por View Transition em volta do render do Turbo Drive. Sidebar (`shell-side`), topo (`shell-top`) e a barra do Turbo trocam na hora, sem cross-fade (classe `chrome`); só a página (`shell-page`) se move, e quanto ela se move depende do que as duas telas têm em comum. `page_transitions.js` compara as trilhas do breadcrumb, marca `html[data-nav]` e roda a transição no `turbo:before-render`. A meta `view-transition` do Turbo fica de fora: ela segura a visita até a animação acabar, e nesse tempo o Turbo descarta o refresh de um broadcast e o frame clicado no meio.

| Navegação | Como se reconhece | Movimento |
| --- | --- | --- |
| `deeper` / `up` | A trilha nova estende a atual (ou o contrário); no mesmo endereço, etapa do `Ui::Stepper` adiante ou atrás | Página desliza 16 px com fade, 250 ms: para a esquerda ao descer, para a direita ao subir |
| `sibling` | Outra trilha (outro item da sidebar) | Fade: 120 ms saindo, 160 ms entrando 60 ms depois. Sem deslizar |
| `same` | Mesma trilha, ou a mesma última migalha (Dados ⇄ Estrutura) | Fade só na página |
| `shell` | Uma tela tem casca e a outra não (login, logout) | Sidebar entra pela esquerda e topo por cima, 250 ms; saem pelo mesmo caminho. A página do `auth` não tem nome (troca na hora) e a da casca entra ou sai em fade |
| `none` | Voltar/Avançar do navegador, mesmo caminho com a mesma query ou outra (campo do builder, página da lista, form com erro), stream, refresh por morph | Nada. A resposta que chega com a prévia do cache ainda em movimento (na hora, se o hover já fez o prefetch) entra por morph na prévia: o movimento vai até o fim e o foco fica |

- **Migalhas e ferramentas.** Cada migalha tem nome pelo rótulo (hash) e cada ferramenta do topo pelo tipo (`shell-presence`, `shell-modes`, `shell-api`, `shell-theme`): a que existe nas duas telas fica ou desliza até o novo lugar (o botão API é `keep`: o rótulo muda de largura, então o retrato novo aparece na hora e o grupo não anima, senão esticaria o retrato); a nova entra em 220 ms e a que sai desliza para fora em 160 ms. Todo movimento usa os tokens de duração (120, 160, 220, 250 ms); os únicos atrasos são os 60 ms da página que entra depois da que sai e os 40 ms do topo que entra depois da sidebar.
- **Partes que ficam.** O que duas telas vizinhas têm igual em cima do conteúdo (título da área, abas, etapas do assistente) leva `data-transition-keep="<chave>"` (`PageHeader.new(keep:)`); com a mesma chave nas duas telas, troca na hora e só o que está embaixo se move. Hoje: assistente de criação (`setup-header`, `setup-steps`), Pessoas/Grupos/Papéis (`access-header`, `access-tabs`) e Atividade (`activity-header`, `activity-tabs`). Tela nova com abas ou etapas acima de uma lista marca as suas.
- **Partes que se movem sozinhas.** `data-transition-part="<nome>"` dá nome próprio a uma parte, com `data-transition-motion`: `start` / `end` (painel lateral: entra e sai deslizando pelo seu lado quando só uma tela o tem; nas duas, fica), `frame` (muda de tamanho cortando, sem esticar o conteúdo) ou nada (fade). Hoje: o builder (`builder-fields` à esquerda, `builder-inspector` à direita, `builder-pending`) e o canvas (`schema-canvas`, `frame`), que vai da tela cheia em Estrutura ao meio do builder. A casca (sidebar, topo, migalhas, barra do Turbo) fica por cima do que se move.
- **Nome único.** Um `view-transition-name` repetido na página faz o navegador abandonar a transição inteira, sem erro. Os nomes acima são da casca e do `data-transition-keep` (o script só nomeia a chave presente nas duas telas); tela não declara `view-transition-name` próprio (`assert_unique_transition_names` no `tenant_shell_test`).
- **Tela nova** não escreve `view-transition-name` nem CSS de transição: herda o movimento da casca pela trilha (se a relação com as vizinhas sai errada, o conserto é na trilha) e, quando couber, marca `data-transition-keep` (o que fica em cima, igual nas vizinhas) ou `data-transition-part` (painel ou área que entra, sai ou muda de tamanho sozinho).
- **Sidebar mobile.** Ao navegar pelo menu, o drawer recua antes da troca da página.
- **Reduced motion.** Sem transição; a página entra em fade de 150 ms.
- **Estado do chrome.** Antes de todo render (prévia do cache, resposta, Voltar), a sidebar recebe o estado do cookie `chrome_collapsed`: nenhuma foto antiga a mostra ao contrário. Estado novo que o chrome guarde no cliente segue a mesma regra.
- **Esperar.** Página inteira não tem skeleton: fica a anterior e, passando de 500 ms, a barra do Turbo em `accent`, 2 px, no topo da janela. Skeleton só no que carrega depois (painel, inspetor, frame *lazy*), desenhado pelo componente dono: moldura real (cabeçalho, fechar, abas), blocos `Ui::Skeleton` só no lugar dos valores, nas mesmas alturas: cabeçalho, linha do título, abas e primeira linha não mudam de lugar quando o conteúdo chega (o `tenant_records_test` mede no painel do registro). Busca que troca uma lista em lugar marca `aria-busy` (60 %), descarta a resposta antiga e mostra erro com "Tentar de novo".

## Ícones

[Phosphor](https://phosphoricons.com/) (MIT), variante **regular**: 16 px em controles, 20 px na navegação. Duotone só em ilustração de estado vazio. Sem outro set. Ícone do tipo do campo no cabeçalho da coluna (texto, número, data, relação…).

No ERB: `<%= icon "house" %>`. Gem `rails_icons --library=phosphor`.

No repositório ficam só os ícones em uso, em [`app/assets/svg/icons/phosphor/regular/`](../../app/assets/svg/icons/phosphor/regular/), [`duotone/`](../../app/assets/svg/icons/phosphor/duotone/) e [`fill/`](../../app/assets/svg/icons/phosphor/fill/) — o helper lê o arquivo daquele nome, não o pacote. Ícone novo: baixar o arquivo avulso de [`phosphor-icons/core`](https://github.com/phosphor-icons/core/tree/main/assets/regular) (ou `assets/duotone` / `assets/fill`; o arquivo vem como `nome-duotone.svg` / `nome-fill.svg` e salva-se como `nome.svg`), ou correr `bin/rails generate rails_icons:sync --libraries=phosphor` e guardar só o arquivo novo (`git clean -fd app/assets/svg` descarta o resto). Nome que não existe levanta `Icons::IconNotFound` ao renderizar: cada tela precisa do seu teste.

## Componentes

Biblioteca `Ui::` em ViewComponent, com catálogo no Lookbook ([ADR 0009](../architecture/decisions/0009-biblioteca-de-componentes.md)). Telas compõem componentes e só usam utilitários Tailwind de layout (`flex`, `grid`, `gap-*`, larguras). Cor, tipo, borda, raio e estado ficam dentro dos componentes. daisyUI fica como base dos primitivos, só dentro de `app/components/`.

Camada flutuante usa o que o navegador dá: `popover` e `<dialog>` já trazem topo de pilha, `Esc`, foco e restauração; o Stimulus só sincroniza `aria-*` e abre o estado de catálogo. Nada de `z-index`, armadilha de foco ou clique-fora à mão. O `anchor-name` é único por instância (derivado do `id`), senão dois `Ui::Popover` na página se ancoram um no outro. Estado que só existe no cliente (aberto, carregando, vazio, erro) entra por argumento inicial do componente, para o preview e o revisor o verem sem rede.

Controle cujo texto visível some num estado (trilho recolhido, só ícone) leva `aria-label`: texto com `display:none` sai da árvore de acessibilidade e o botão fica sem nome. O teste asserta o nome nesse estado, não só no aberto.

| Componente | Especificação |
| --- | --- |
| `Ui::Button` | Raio 6, peso 500, alturas 28/32/40. **Padrão**: preenchido neutro (fundo `text`, texto `bg`). **Cromático**: `accent` + `on-accent`, só quando o layout pede (publicar). **Secundário**: `surface` + hairline `border`. **Ghost**: sem fundo, texto `text-2`. **Perigo**: `surface` + hairline, texto `danger`. `type: :submit` traz um spinner que só aparece enquanto o form está `aria-busy` (o Turbo marca e desabilita o botão durante o envio) |
| `Ui::IconButton` | Só ícone, quadrado 28/32/40, ícone de 16 px; `label` vira `aria-label`. Mesmos tons do `Ui::Button`, padrão ghost |
| `Ui::ButtonGroup` | Botões lado a lado com hairline entre eles, raio 6 só nas pontas, todos no tom secundário; `role="group"` com `aria-label` |
| `Ui::SegmentedControl` | Escolha única de 2 a 6 opções, rádios nativos (submete sem JS). Trilho `surface` + hairline `border`, raio 8, folga 2 px; opção 28 px, raio 6, `text-2`; marcada `muted` + `text` 500. Erro: contorno `danger` e mensagem 12 px `danger` ligada por `aria-describedby` |
| `Ui::Tabs` | Abas de navegação: cada aba é um link (sem JS, sem `role="tablist"`), `nav` com `aria-label`. Linha com hairline `border` embaixo, folga 16 px, intervalo 20 px; aba 40 px, 14 px `text-2`, hover `text`; atual `text` 500 com sublinhado de 2 px `text` e `aria-current="page"`. Contagem 12 px `text-3` tabular. Desabilitada: sem `href`, `text-3`. Estreito: rolagem horizontal só dentro do componente, sem barra (a aba cortada na borda indica que há mais), e a atual entra na vista ao carregar; a aba tem folga lateral e o `nav` folga vertical (sem alterar o ritmo) para o anel de foco não ser cortado |
| `Ui::Breadcrumb` | `nav` com `ol`, 14 px, intervalo 6 px. Ancestrais `text-3` sem sublinhado (hover `text`), separador `/` `text-3` oculto do leitor; o último item é a página atual: texto sem link, `text` 500, `aria-current="page"`. Abaixo de `sm` (640 px) só a página atual: ancestrais e barras ficam ocultos; a partir de `sm`, quebra de linha |
| `Ui::Pagination` | Anterior/próxima em `Ui::IconButton` ghost 28 px; números de 28 px, raio 6, 13 px `text-2` tabular, hover `muted`; atual `muted` + `text` 500 sem link. Janela: até 7 páginas todas, acima `1`, `página ± 2` e a última, com `…`. Estreito (< 640 px): só anterior, atual e próxima. Sem texto de intervalo |
| `Ui::Stepper` | Passos só de leitura, `ol` 13 px. Marcador de 20 px em pílula, 11 px: feito `text` com `check` na cor `bg` (e "(concluída)" só para leitor de tela); atual `accent` + `on-accent`, rótulo `text` 500; futuro hairline `border-strong` e `text-3`. Conector 20 × 1 px `border-strong`. Estreito: quebra de linha |
| `Ui::Link` | `accent`, sublinhado visível, hover `accent-hover`. Externo: nova aba com aviso só para leitor de tela. Desabilitado: sem `href`, `text-3` |
| `Ui::Field` | Rótulo 13 px `text-2` acima; um controle por slot (`with_input`, `with_textarea`, `with_select`, `with_number_input`, `with_date_input`, `with_file_drop`, `with_combobox`); ajuda 12 px `text-3` e erro 12 px `danger` abaixo, ligados por `aria-describedby`. Erro: contorno `danger`. `required: true`: `*` em `danger` no rótulo (escondido do leitor de tela) e `aria-required` no controle. `with_label_link` põe um `Ui::Link` no fim da linha do rótulo ("Esqueci a senha") |
| `Ui::CodeInput` | Código de uso único: seis caixas de 48 px em grade, `surface`, contorno `border-strong`, raio 6, 16 px tabular, centradas. Só dígitos; colar em qualquer caixa preenche as seis e descarta o resto; Backspace na caixa vazia volta; a sexta envia o form uma vez. O form manda **um** campo (`code`): sem JS é esse campo único (`one-time-code`, `inputmode=numeric`), com JS ele some e recebe os dígitos. Grupo `role="group"` com o nome do rótulo; cada caixa diz "Dígito n de 6". Ajuda e erro como o `Ui::Field` |
| `Ui::Input` / `Ui::Textarea` / `Ui::Select` | Controle 28/32/40 (textarea em linhas), `surface`, contorno `border-strong`, raio 6, 14 px; identifier e documento em mono 13 px; placeholder `text-3`. `aria-invalid` → contorno `danger`. O `Select` troca a seta nativa por `caret-down` (16 px, a 10 px da borda direita); `bare: true` tira contorno e fundo (40 px, texto 13 px `text-2` à direita), para escolher dentro de uma linha de texto |
| `Ui::Checkbox` / `Ui::RadioGroup` | Nativos de 16 px com `accent-color` `accent`, rótulo à direita 14 px `text`; o grupo é um `fieldset` com legenda 13 px `text-2`. Com formulário, o checkbox envia `"0"` desmarcado. Use `stacked: true` para alinhar o rótulo acima do controle em uma grade de campos |
| `Ui::Switch` | Checkbox nativo desenhado como trilho: desligado `muted`, ligado `accent`, transição 120 ms. Uma forma só: rótulo, dica e erro à esquerda e o trilho na borda direita, centrado no texto, para uma coluna de switches ficar alinhada (configurações, inspetor). O checkbox continua à esquerda do rótulo |
| `Ui::NumberInput` / `Ui::DateInput` | Texto no formato do locale (`R$ 1.240,00`, `18/10/2026`), números tabulares, mascarado por Stimulus; um campo oculto leva o valor canônico (`1240.50`, `2026-10-18`). Sem JS, o oculto mantém o valor inicial. O número só aceita dígitos, um `-` no início, um separador decimal (o segundo é descartado) e milhar antes dele; o resto é descartado ao digitar ou colar |
| `Ui::FileDrop` | Um arquivo: área `surface` com contorno `border-strong` sobre um `input[type=file]` nativo; arrastando → contorno `accent` e fundo `accent-soft`. Sem ícone |
| `Ui::Status` | Ponto de 8 px + texto; a cor fica só no ponto. Tons: `neutral` (`text-3`), `strong` (`text`), `accent`, `accent_soft` (`accent` a 40%), `success`, `warning`, `danger` |
| `Ui::Chip` | Pílula de 22 px (32 px com `size: :md`, ao lado de um controle), 13 px, uma linha com reticências. `neutral` (`bg` + hairline; valor de relação e de enumeração, com `href:` vira link e com `tone:` ganha o ponto de 8 px nos tons do `Ui::Status`), `filter` (`accent-soft`, com `remove:`), `brand` (`brand` + `text` 500, "Novo"). `remove: { label:, href:, data: }`: botão (ou link com `href`) de 22 px com o ícone `x` e `label` como nome acessível, irmão do link do rótulo, nunca dentro dele. `disabled:` → `text-3`, sem `href`, remover desabilitado |
| `Ui::Combobox` | Escolha com busca, única ou múltipla: caixa de controle (32 px, cresce em linhas quando os chips quebram) com os chips das escolhas, o campo (`role="combobox"`, sem `name`) e `caret-down`; lista com sombra de elevação 1, hairline, raio 8, opção de 32 px (ativa `muted`, escolhida `accent-soft` com `check`), 240 px de altura máxima. `options:` filtra no navegador; `src:` busca no servidor (`q`, `exclude_ids[]`; resposta HTML com `Ui::Combobox::Option`, no máximo 200). Valores em campos ocultos (`name[]` no múltiplo). Estados `idle`, `loading`, `empty`, `error` e `open:` aceitos já no HTML para o catálogo. Teclado: ↓ ↑ Enter Esc Tab, Backspace remove o último chip. Sem texto livre: sair restaura o rótulo escolhido. Sem JS, mantém os valores iniciais. A lista abre para baixo, sem colisão (o `Ui::Popover` existe; usá-lo na lista fica para uma fatia própria) |
| `Ui::Kbd` | Mono 11 px, hairline, raio 4. Com `G` armado ([keyboard.md](./keyboard.md) § Retorno), aparece à direita de cada item da sidebar e no gatilho do perfil; sem sidebar visível, num chip ao pé da tela (`surface`, hairline, camada 1, raio 8, caption `text-2`; `G` e cada destino como `Kbd` + rótulo), sem receber o ponteiro e oculto do leitor |
| `Ui::Badge` | Contagem ao lado de um rótulo: 12 px `text-3`, tabular, formatada pelo locale; `max` mostra "99+". Sem fundo nem borda |
| `Ui::Avatar` / `Ui::AvatarStack` | Iniciais em pílula 20/24/32 px (40 no cabeçalho do painel), 600, `muted` + `text-2`; nome em `aria-label`. Pilha com sobreposição de 6 px e contorno de 2 px na cor `bg`; excedente vira "+N" com nome acessível |
| `Ui::Code` | Inline: mono 12 px, `muted`, raio 4. Bloco: `surface` + hairline, raio 8, rolagem horizontal |
| `Ui::CopyField` | Valor em mono 13 px num campo só de leitura de 32 px com botão de copiar; o ícone vira confirmação por 2 s e uma região `role="status"` avisa o resultado |
| `Ui::Timestamp` | `<time>` com a data absoluta no `title`; relativo até 7 dias ("há 2 minutos"), depois a data do locale; tabular |
| `Ui::Popover` | Painel flutuante ligado a um gatilho (`Ui::Button`, ou `Ui::IconButton` com `icon:`): `popover` nativo + âncora CSS, sem biblioteca. `surface` + hairline, raio 8, camada 1, folga 12, até 320 px, 60 vh com rolagem; fade de 160 ms. `placement:` `bottom_start` (padrão), `bottom_end`, `top_start`, `top_end`; sem espaço, vira para o outro lado (também no canto). Esc e clique fora fecham e o foco volta ao gatilho. Nome em `label:`. `open:` abre na carga (catálogo). O `anchor-name` é aplicado pelo Stimulus pelo CSSOM (a CSP não tem `unsafe-inline`: um `style=""` é descartado). `trigger_element` recebe um gatilho que não é botão (o chamador aponta `popovertarget="<id>-panel"`), `full_width: true` ocupa a coluna e `match_width: true` mantém o painel ao menos tão largo quanto o gatilho (e 12 rem, para gatilho de trilho) |
| `Ui::Menu` | `Ui::Popover` cujo painel é `role="menu"`: itens de 32 px (14 px, raio 6; ativo `muted`) com ícone de 16 px, atalho em `Ui::Kbd` e tom `danger`; botão (com `data:`) ou link; desabilitado = `aria-disabled`, fora do teclado. Separador de hairline. Teclado: ↓ ↑ (circular), Home, End, Esc, Tab; abrir pelo gatilho com ↓/↑ foca o primeiro/último item. Sem *typeahead*. Item `current: true` ganha `aria-current`, peso 500 e `check`; `detail:` é uma legenda 12 `text-3` à direita do rótulo (o projeto de um modelo); com `method:` e `href:` é um formulário (Sair é um `DELETE` que funciona sem JS) |
| `Ui::Tooltip` | Nome curto de um controle focável (o conteúdo): invertido (fundo `text`, texto `bg`), 12 px, raio 6, camada 1, até 240 px, `popover` manual com âncora e *flip*. Abre na hora no foco do teclado e após 400 ms no *hover*; Esc, sair e rolar fecham; fica aberto com o ponteiro sobre ele; toque não abre. Liga `aria-describedby` ao controle. Nada só existe nele. Âncora aplicada pelo Stimulus, como no `Ui::Popover` |
| `Ui::Dialog` | Modal no `<dialog>` nativo: `surface` + hairline, raio 12, camada 2, 400/520 (padrão)/640 px (`100% − 32 px` no estreito), cabeçalho de 48 (cresce se um título longo quebrar) com título 16/600, `x` e hairline embaixo, corpo rolável, rodapé de 56 com hairline e ações à direita (Cancelar, depois a principal). Véu atrás; entrada de 220 ms. Foco no primeiro campo (ou `autofocus`, ou o `x`), preso dentro, devolvido ao gatilho. `dismissible: false`: sem `x`, Esc e véu não fecham. O gatilho aceita `icon:` (vira `Ui::IconButton`) ou `leading_icon:` (ícone antes do rótulo) |
| `Ui::Drawer` | `Ui::Dialog` encostado à direita (`side: :left` à esquerda): altura total, 480 px (100% no estreito), raio 12 nos cantos voltados para a página, camada 2; desliza em 220 ms |
| `Ui::Toast` | Invertido (fundo `text`, texto `bg`, camada 2) ou `neutral` (`surface` + hairline, camada 1, com o ícone colorido do tom, como no `Ui::Callout`: `info`, `success`, `warning`, `danger`); raio 8, 13 px. Ação "Desfazer" em 600 sublinhada, um `button_to` (funciona sem JS); some em 5 s, 8 s com ação (`duration:`, 0 = não some), pausa com o ponteiro ou o foco; `x` para dispensar. `danger` é `role="alert"`, os demais `role="status"`. O contêiner e a pilha são da casca; o flash de hoje não muda |
| `Ui::Spinner` | Anel de 16/20/32 px: trilho `border-strong`, arco `accent`; gira só sob `motion-safe`. `role="status"` com o rótulo (padrão "Carregando") só para leitor de tela |
| `Ui::Skeleton` | Blocos `muted`, raio 4, pulso só sob `motion-safe`. Linhas de 12 px (1 a 8, larguras 70/90/50 % em ciclo) ou um bloco de 64/128/192 px; a largura nunca vem de fora. `role="status"` e `aria-busy`, blocos ocultos do leitor |
| `Ui::Progress` | Barra de 6 px em pílula, trilho `muted`, preenchimento `accent` (`danger` no erro). Rótulo 13 px `text-2` à esquerda e contagem `NN%` tabular à direita; sem valor é indeterminada (40 % que pulsa sob `motion-safe`, sem contagem). `role="progressbar"` com `aria-valuemin/max/now` e o rótulo em `aria-label` |
| `Ui::EmptyState` | Centralizado, 48 px de folga vertical. Ícone duotone opcional de 40 px `text-3`; título 16/600 (`h2` a `h4`; `h1` quando é a página de erro, 403 e 404), texto 13 `text-2` com no máximo 48 ch; ação padrão + secundária, lado a lado e em coluna no estreito (ex.: "Importar planilha", "Criar fornecedor"). A secundária exige a primária |
| `Ui::Callout` | Mensagem de página ou bloco: `surface` + hairline `border`, raio 8, ícone de 16 px na cor do tom (`info` em `accent`, `success`, `warning`, `danger`) e texto sempre `text` / `text-2`; título 14 `text` 500 opcional. `danger` é `role="alert"`, os demais `role="note"`. Sem fechar nem ação própria. Não entra dentro de cartão, secção de painel ou célula (ali é texto direto); fica para o topo de página ou de formulário e para erro ou aviso que bloqueia uma ação |
| `Ui::Card` | Bloco real com contorno: `surface` + hairline `border`, raio 8, camada 0 (sem sombra), folga 0/12/16/24 px (padrão 16). Não clicável. Título e ações são do `Ui::Section` dentro dele |
| `Ui::Section` | `<section>` ligada ao título 16/600 (`h2` a `h4`); descrição 13 `text-2`, ações à direita do título (no estreito, numa linha própria alinhada à direita), corpo a 16 px. Sem fundo nem borda |
| `Ui::Divider` | Hairline `border`: `<hr>` na horizontal, `role="separator"` na vertical. Com `label`, kicker mono 11 px `text-3` no meio, só na horizontal |
| `Ui::DescriptionList` | `<dl>` de pares termo/valor. Empilhado: termo 12 px `text-2` sobre o valor 14 px `text`. Em linha (a linha do painel): 44 de altura mínima, termo de 128 px em 13 px `text-2` e valor, hairline `border` entre linhas, empilha no estreito. Identifier em mono 13 px. Sem valor: travessão `text-3` que o leitor lê como "Sem valor" |

Composições da casca (ver as capturas da visão alvo):

| Composição | Especificação |
| --- | --- |
| AppShell | Os três hosts (`AppShell` em `app/components/`, dados já resolvidos pelo layout; navegação D1 em `ChromeHelper#shell_navigation`). Sidebar `sidebar` de 240 px / trilho de 56 px (estado em `data-collapsed`, cookie `chrome_collapsed` lido pelo servidor): lockup e botão de recolher, seletor de projeto no tenant (`Ui::Menu` de links, sigla em `Ui::Avatar`; admin e portal vão do lockup direto para a busca, sem rótulo de host), itens com ícone regular de 20 px sob secções de kicker mono **estáticas** (sem recolher; a rolagem da lista não mostra barra; a Conta fica só no menu do perfil); ao recolher, ícones e avatares não se movem (o texto some em fade, as alturas do kicker e do hairline animam), e os menus do projeto e do perfil têm a largura do botão, perfil fixo ao pé (`Ui::Menu` com Conta e Sair). No trilho só o ícone, com `Ui::Tooltip`; sem kicker e sem menus por secção. A página não abre outro `main`: ela fica no `main#main` da casca (`page_main` devolve um `div` lá). Por enquanto o nome da tela é o item `aria-current=page` do breadcrumb (uma página fora da navegação, como 404/403, é a trilha inteira, sem cair em Home); o `h1` de cada tela entra quando a fase que a revisa a migra (F3–F6). Topo de 48 px (`AppShell::Topbar`, sem slot genérico; a página entrega `content_for :shell_presence` / `:shell_modes`): só navega. `Ui::Breadcrumb` à esquerda; à direita, nesta ordem e só na tela que tem, presença, Dados · Estrutura, API e tema (lugar reservado, entra depois). Nenhuma ação de criar, salvar, descartar ou exportar: elas ficam na tela. Abaixo de 768 px a mesma navegação abre num `Ui::Drawer` à esquerda. Abaixo de `sm`, um botão com ícone e rótulo mostra o destino entre Dados e Estrutura, com altura visual de 32 px dentro do alvo de toque de 44 px. "Pular para o conteúdo" é o primeiro foco. Busca na sidebar: botão "Buscar ou ir para…" com `Ui::Kbd` `⌘ K` (só o ícone, com tooltip, no trilho) que abre a paleta (`CommandPalette`, `<dialog>` nativo com `Ir para`, `Registros` (só tenant) e `Ações`; ver behavior.md § Transversal). Presença só na grade de registros (`Ui::AvatarStack` `md`, `max: 2`) |
| Barra de lista | Abaixo das abas (ativa com sublinhado `text`). Busca sempre primeiro, 280 px; depois chips de filtro na altura da busca e "Filtro" numa pílula de borda tracejada; à direita as ações, a principal por último. A contagem e a paginação ficam no rodapé; não repetir "X de Y" na barra de busca e filtros. Vale para a grade (ordenação e exportar à direita) e para toda lista |
| Lista de leitura | Para o que não é registro. Tabela num cartão com hairline, ou galeria quando o assunto pede: cartões separados por espaço, cada um com hairline e raio 8, sem sombra; cada célula com o nome 14/500 e linhas de rótulo 12 px `text-3` + valor 13 px, valores em texto (não chips) com “+N”, célula aberta em `accent-soft`; 1, 2 ou 3 colunas pela largura da lista (container query). Linha 48 px, primeira coluna com nome e segunda linha de 12 px, ações em menu no fim, linha aberta em `accent-soft`. Abaixo de `sm` (`ResourceList`) não há cabeçalho de tabela nem cartão por linha: cada linha tem duas linhas, a identidade (ou a primeira coluna) com o menu de ações no fim e, embaixo, as outras colunas não recolhidas em 12 px `text-3` com gap de 12 (status em `Ui::Status`, tags em texto com "+N"); a linha inteira abre o painel |
| Tags em lista | Até 2 (3 em projetos) e um "+N" com os demais no `title` e no nome acessível, como a pilha de avatares |
| Painel de detalhe | Sobre ou ao lado da lista de leitura, sem véu, na medida do painel do registro. Barra com o kicker do tipo (Pessoa, Grupo, Projeto, Evento, Organização, Papel) e, à direita, ↑ ↓, **Abrir** (ghost `sm`, ícone `arrows-out`, se a página própria oferece recursos adicionais) e fechar; título 20/600 e linha de apoio; secções 14/600; ações de editor na linha do título, sem rodapé, ação de risco por último; medidas em [Painéis, diálogos e faixas](#painéis-diálogos-e-faixas) |
| Página do registro | Título no campo de exibição, kicker `Tabela · #id` e metadados abaixo da linha de título e ações; campos em duas colunas quando há espaço, com texto longo e arquivos em linha inteira; relacionados em abas com busca e tabela de leitura no estilo da grade e, por último, **Histórico** (só com `audit:read`, com a contagem): `HistoryTimeline` `:full` sob a faixa "Mais recente primeiro" · **Ver na Atividade**; editar na mesma página, com as ações na linha do título. No estreito os campos empilham, as ações descem para uma linha própria alinhada à direita e a tabela rola dentro do cartão |
| Histórico | `HistoryTimeline`: linha do tempo vertical, mais recente primeiro, linha de 1 px pelo centro dos avatares, sem cartão por evento. `:full` (página do registro): dia em kicker mono ("Hoje, …"), hora mono em coluna de 44 (na linha 2 abaixo de `sm`), avatar de 24, frase com o ator em 600 e a origem mono, e o que mudou em `HistoryChanges`: cartão de hairline de até 760, uma linha de 36 por campo, rótulo de hoje em 160 (136 no Atividade) e antes → depois só do que a trilha guardou; vínculos em `Ui::Chip` com +/−. `:summary` (painel do registro, Auditoria da organização no admin): duas linhas, a frase (até 3 campos e "+N") e o tempo relativo com a origem, avatar de 20; no fim da lista, sem divisor, o último item é "Ver histórico completo" (`Ui::Link`) com `plus` na bolinha de 20. Sistema e API são um círculo `muted` + `text-2` (como o avatar de pessoa) com ícone. Vazio e erro em `Ui::EmptyState` |
| Página de detalhe | Pessoas, Grupos, Projetos, Atividade e Organização do admin usam a composição de Conta e Configurações (`PageColumns`): âncoras de seção em “Nesta página”, ficha aberta no centro e atalhos da tela no rail. Abaixo de `xl`, as seções com abas seguem a mesma regra de `?section=`. Ambiente do portal usa a composição com um cartão de dados em todas as larguras |
| Coluna de contexto | Opcional; largura e viewport na tabela de [Painéis, diálogos e faixas](#painéis-diálogos-e-faixas); nunca junto do painel. Sem divisor com a página. Detalhes de apoio em kicker + 13 px, sem cartões, e os atalhos da tela no fim (`⌘ K` e as teclas declaradas pela tela; o retorno visual das teclas fica no alvo, na sidebar e no chip, não aqui). Nada essencial mora nela |
| Referência da API | Exemplos no centro: pedido com linguagem e autenticação, resposta por código, copiar em cada um. Campos em coluna de apoio, abaixo dos exemplos em tela estreita |
| Guia público da API (`/docs`) | Corpo da [spec do guia](../../.agents/references/landing/spec.md#guia-público) na moldura pública: `Ui::GuideNav` (232 px, busca que filtra os itens e anuncia quantas seções restaram numa região `status`, selo de método mono 11 px 44 × 20 raio 4; abaixo de `lg`, `select` “Nesta página” de 44 px que só abre a seção com Enter ou escolha por ponteiro: as setas só mudam a opção e sair do campo volta à seção atual), `Ui::GuideHeader` (kicker mono com ponto `brand` de 8 px; **título do guia** 32/40 desktop e 28/32 estreito, 600; abertura 16/24 `text-2`; nota mono 13 `text-3` com o **marcador** `[+]` antes) e `Ui::CodePanel` na faixa `graphite` (cabeçalho de 44 px numa linha com rótulo mono, `Ui::TabList` e Copiar; código mono 13/22, padding 12/16; nota no rodapé; seletores à direita, 8 px entre si e antes do Copiar; abaixo de `lg` a autenticação desce para a faixa própria, alinhada à borda do Copiar, Copiar só com ícone 32 px (toque 44); se copiar falha, o botão mostra 2 s o estado de falha, rótulo desde `lg` e `warning-circle` abaixo, e a região `status` o anuncia, o código quebra linha com recuo pendente de 2 ch e as respostas que não cabem viram um `select` nativo mono de 28 px (toque 44) com o ponto de status; resposta sem corpo (204) só com a nota e Copiar desabilitado). `Ui::GuideFields`: coluna de campos colapsável (`h2` com botão, contagem mono `text-3`, seta de 16 px; aberta desde `lg`, fechada abaixo), 328 px à direita desde `xl` e abaixo dos exemplos com hairline 24 / 24 até lá; chave mono 12 px, tipo à direita, regra abaixo; a chave marcada pinta as linhas do exemplo com fundo `accent-soft` e a chave em `accent`. `Ui::TabList`: abas reais (`tablist`, `aria-selected`, `aria-controls`, setas, Home e End, uma só na ordem de Tab), trilho como o `Ui::SegmentedControl`, aba de 28 px com toque de 44 por pseudo-elemento e ponto de status opcional. Fica na moldura pública (abaixo) |
| Moldura pública | `PublicFrame` (layout `public`; hoje o guia, a landing com a #536). Contêiner de 1248 px com hairlines `border` dos lados desde `lg` (sem elas abaixo, folga 16). Navegação e conteúdo têm no mínimo a altura da viewport: o rodapé fica sempre abaixo da dobra, mesmo em página curta. Navegação fixa no topo, 64 px (56 abaixo de `md`), `bg` com hairline embaixo: lockup, links 14 px `text-2` (atual `text` 500 com `aria-current`), à direita Entrar (ghost) e Criar conta (padrão), ou Painel com sessão. Abaixo de `md` os links somem para um botão de menu de 44 px que abre um `<dialog>` de tela cheia: linhas de 56 px com número mono, ações de 44 px em largura inteira e tema e idioma no pé. Rodapé na faixa `graphite`: marca, frase 14 `text-2` e colunas Produto, Docs e Conta (kicker mono, links 14 px; 2 colunas abaixo de `lg`, marca + 3 × 220 desde `lg`); embaixo, hairline, assinatura mono e os botões de tema e idioma: 32 px, raio 6, hairline `border`, ícone 16 (`sun`, `moon`, `globe` + código mono), toque de 44 abaixo de `sm`, `Ui::Tooltip` |
| Grade | Cabeçalho quieto 13/500 `text-2` com ícone do tipo, sem maiúsculas. Linha 36 px, hairline entre linhas, sem zebra. Linha aberta em `accent-soft`; marcada em `muted`. Célula em edição com anel `accent` inset. Identifier em mono, valores tabulares e alinhados à direita |
| Publicação do construtor | `PublicationReview`: **um elemento só** no canto superior direito do diagrama (no da coluna de campos sem ele), no lugar do status, do chip de pendências e do Publicar solto. Pílula de 32 px, raio pílula, 13 px/500, sombra camada 1 nos estados clicáveis; abaixo de `sm` só o ícone (ou o contador) e a seta, o nome inteiro em `aria-label`. Seis estados: **rascunho** (`accent-soft` sobre `surface`, opaco sobre o diagrama, borda `accent` a 35 %, texto `accent-hover`, `pencil-simple` num círculo de 18 px `accent`/`on-accent`, "Publicar rascunho"), **com alterações** (mesmo tom, contador no mesmo círculo, "Publicar alterações"; o círculo fica a 7 px da borda em todos os lados, concêntrico com a ponta da pílula), **com bloqueio** (neutra, `warning` em `danger`, "N bloqueio(s)"), **publicando** (pílula neutra com spinner `accent`; **não é botão**), **publicado** (pílula neutra sem sombra, como a de publicando, `check-circle` `success`, "Publicado" `text-2`; **não é botão e não tem popover**) e **erro** (neutra, `x-circle` `danger`, "Falhou ao publicar", abre sozinha). Os clicáveis abrem um popover de 340 px (`bottom_end`): corpo com 12/14 px e gap de 8 px (erros da base no topo em `danger`, bloqueios, depois "N alterações a publicar" 500 e a lista em `text-2`), e **rodapé de 48 px** com hairline (abaixo de `sm`, altura pelo conteúdo com 8 px de folga vertical): à esquerda uma nota de 12 px `text-3` (motivo do bloqueio ou "Salve o campo antes de publicar"), à direita o `Ui::Button` cromático `sm` "Publicar" (desabilitado com bloqueio ou campo não salvo). Quem só lê vê o estado sem o rodapé. Rascunho sem nada a publicar (junção ainda em rascunho) é a mesma pílula neutra, como o publicado |
| Barra de lote | Invertida (fundo `text`), flutua sobre a grade com a contagem e as ações; Esc limpa |
| Painel do registro | Lateral (camada 2; medidas em [Painéis, diálogos e faixas](#painéis-diálogos-e-faixas)), kicker mono do modelo e id na barra, título 20/600, status e valores-chave, abas Campos / Arquivos / uma por relação e, com `audit:read`, **Histórico** por último, sem contagem: `HistoryTimeline` `:summary` com os 5 últimos e **Ver histórico completo** (aba da página), lida só nessa aba e com skeleton próprio de 5 linhas; ↑/↓ troca de registro |
| Paleta de comandos | Diálogo de 640 px, raio 12, camada 2, sobre o véu; grupos em kicker mono (Ir para, Registros, Ações); atalhos visíveis no rodapé |
| Autenticação | Login, código, cadastro, senha e reautenticação dos três hosts (layout `auth`; redesenho aprovado em 2026-11-17, ainda não construído: [direção e canvas](../../.agents/references/auth/README.md)). Hoje: coluna de 400 px centrada, marca acima, `AuthCard` (`surface`, hairline, raio 12, folga 28). Título 24/600 e linha de apoio 13 `text-2`; cabeçalho de ambiente no tenant (iniciais, nome, host em mono) ou kicker "Administração" com `shield` no admin. Corpo com `Ui::Field` 40 px e botão 40 px de largura inteira; alternativas sob "ou" (`Ui::Divider` com rótulo) em secundário; rodapé 13 px centrado. Erro de credencial em `Ui::Callout` `danger` no cartão; indisponível em `info`; limite de taxa no toast |
| Fluxo em passos | Cabeçalho de fluxo com marca reduzida, stepper (feito = `text`, atual = `accent`), resumo à direita e ações no pé |
| Ambiente | `EnvironmentIdentity` (monograma, nome, status) é a cabeça do cartão de pronto (`EnvironmentCard` welcome), do compacto e da tela do ambiente. **Acessar fica na linha da identidade, nunca ao lado do endereço**: o `Ui::CopyField` da URL ocupa sozinho a linha de baixo; abaixo de `sm` o botão continua na linha do nome e diz só "Abrir" (o nome inteiro no `aria-label`). Provisionamento (`ProvisioningStatus`): a barra marca o passo: fila 0 ("Pedido enviado", nada corre ainda), recebido pelo job 10 ("Pedido recebido", meio degrau, com o envio marcado), depois degraus de 20 (banco 40, estrutura 60, projeto 80, pronto 100). Toda mudança de status ou fase move a barra. Na primeira vista do pronto após acompanhar a criação: a fase que corria fecha, ~250 ms depois "Pronto" é marcado e a barra enche; tudo marcado fica ~600 ms e o cartão entra com fade e 8 px em 220 ms `ease-ui`. Com movimento reduzido, direto |

## Painéis, diálogos e faixas

Um padrão só para painel lateral, diálogo, drawer e lista: a ação principal sempre no mesmo lugar, o risco sempre no fim, as faixas com duas alturas.

**Painel × viewport × largura** (`sm` 640, `md` 768, `lg` 1024, `xl` 1280; constantes em `AppShell`, salvo onde a linha diz outra)

| Peça | Abaixo de `md` | `md`–`lg` | `lg`–`xl` | `xl`+ |
| --- | --- | --- | --- | --- |
| Menu (`AppShell::Sidebar`) | `Ui::Drawer` à esquerda | 240 (56 recolhido) | 240 (56) | 240 (56) |
| Painel do registro (`RecordPanel`) e de detalhe (`DetailPanel`), `AppShell::PANEL` | tela inteira | tela inteira | 480, flutua sobre a lista encostado à direita (camada 2, sem véu; a lista não encolhe) | 480, ao lado da lista |
| Inspetor do construtor (`FieldInspector`, `ModelBuilder`) | tela inteira | tela inteira | metade da tela | 320 |
| "Nesta página" (`PageColumns`) e coluna de atalhos (`ContextRail`), `AppShell::ASIDE` | não | não | não | 260 |
| Abas de secção numa página (`SettingsLayout`, `DetailPanel` em página), `AppShell::TABS[:page]` | sim | sim | sim | não ("Nesta página" ou secções empilhadas) |
| Abas de secção no painel (`DetailPanel` em painel), `AppShell::TABS[:panel]` | sim (tela inteira) | sim (tela inteira) | não (secções empilhadas) | não |

A coluna de contexto das homes (`ContextRail` com `wide:`) só aparece a partir de 1440 px (`min-[90rem]`), para o painel manter a largura entre `xl` e 1440. As peças das homes (`Home::Header`, `Rows`, `Tiles`, `Steps`, `Feed`, `Team`, `Usage`) servem às homes do ambiente, do projeto e do admin.

Em tela inteira, o painel mantém o foco na camada até fechar. Entre `lg` e `xl`, se um controle da lista em foco pelo teclado estiver totalmente coberto, o painel fica transparente enquanto esse controle tem foco. A ficha aberta e os dados em edição permanecem na tela ao sair desse controle.

**Largura máxima por tipo de página**

| Tipo | Largura | Onde |
| --- | --- | --- |
| Leitura e formulário (`AppShell::READING`) | 720 | Conta, Configurações, ficha em página (`DetailPanel` `surface: :page`), edição de pessoa e de grupo, Ambiente e as páginas do portal |
| Página larga (`AppShell::WIDE`) | 1152 | Página do registro (`RecordPage`) e do papel (`RolePage`) |
| Lista e grade | largura toda (até a da casca, 1440) | Listas de leitura e grade de registros |

Autenticação (400), landing e páginas de erro têm medida própria.

**Faixas: dois números só**

| Faixa | Altura | Padding horizontal |
| --- | --- | --- |
| Barra da casca (`AppShell::Topbar`) | 48 | 16 (24 em `md`+) |
| Barra do painel (`DetailPanel`, `RecordPanel`, `FieldInspector`) | 48 | 16 |
| Cabeçalho do `Ui::Dialog` e do `Ui::Drawer`, com hairline embaixo | 48 | 16 |
| Rodapé com botões (`Ui::Dialog`, `Ui::Drawer`, `SettingsSection`) | 56 (botão de 32 + 12) | 16 (20 a partir de `sm` no `SettingsSection`, que é cartão de página) |
| Rodapé de lista (`Collection::Footer`: contagem e páginas) | 48 | 16 (24 em `md`+) |
| Rodapé de popover com botão `sm` | 48 | 14 |

Título do diálogo 16/600. A barra do painel tem o kicker mono do tipo à esquerda. Nos painéis de detalhe e de registro, a navegação ↑ ↓ e o botão **Abrir**, quando presentes, ficam à direita, antes de fechar.

**Ações**

- Painel lateral: as ações de editor (Editar, Adicionar pessoa…) ficam **na linha do título, à direita**, no máximo duas visíveis; o resto vai para um `Ui::Menu`. O painel **não tem rodapé**.
- Diálogo e drawer: ações no rodapé, **à direita**: Cancelar (secundário) e depois a principal (padrão neutro). Se a ação destrói, ela ocupa o lugar da principal com a variante Perigo. Nunca accent, salvo publicar.
- `SettingsSection`: nota à esquerda e ações à direita, a principal por último.
- Inspetor do construtor (`FieldInspector`): é um painel. Descartar e Salvar na linha do título, Salvar por último, sem rodapé; Excluir na zona de risco, último bloco do conteúdo. Desenho próprio só no canvas, no arrastar dos campos e no editor de valores da enumeração.
- **No estreito** (abaixo de `sm`) as ações não mudam de lado: as da linha do título (`RecordPage`, `RolePage`, `Ui::Section`, `DetailPanel`) descem para uma linha própria alinhada à direita, na ordem do desktop; no `SettingsSection` a nota fica em cima, na largura toda, e os botões embaixo, à direita; rodapés de diálogo e drawer seguem à direita e quebram para a direita. Nunca à esquerda nem centrados, nem em largura total, nem numa barra fixa no fim da tela. Exceções que já empilham na largura toda: o `AuthCard` (botão único do formulário) e o `Ui::EmptyState`.

**Conteúdo do painel** (`DetailPanel` e o corpo do `RecordPanel`)

- O painel lateral é opaco no carregamento e nas animações de abertura e fechamento. O skeleton sinaliza o carregamento e o movimento usa apenas `translate` e largura.
- Título 20/600; bloco do título e corpo com padding lateral de 16 abaixo de `sm` e 20 a partir dele, 20 em cima, e 24 de espaço entre blocos (cabeçalho, secções, zona de risco). Na própria página a ficha não tem caixa com rolagem: rola a página.
- **Abas de secção.** Onde a tabela acima diz (página abaixo de `xl`; painel enquanto ocupa a tela), um `DetailPanel` com duas ou mais secções e um `SettingsLayout` mostram as secções como `Ui::Tabs` (links para `?section=`, sem JS) e só a atual aparece. Cada `DetailPanel::Section` tem `key:` fixo, nunca o título traduzido, e a aba de uma lista leva a contagem; a zona de risco fica na aba Detalhes (ou na última). No `SettingsLayout` o id de cada secção é a sua aba, um id fora de `sections:` é erro, e o que a coluna de contexto diz vira nota no cabeçalho. Uma ação que sai da página (salvar rejeitado, reautenticação) volta à aba de onde partiu.
- Cabeçalho: avatar de 40 (opcional), título 20/600, linha de apoio 13 `text-2`, ações à direita no topo.
- Secção (`DetailPanel::Section`): título 14/600 com o link opcional à direita; 8 entre o título e o conteúdo; legenda (`DetailPanel::Caption`) 12 `text-3`.
- Linha de informação (`DetailPanel::Fact`), uma medida só: 44 de altura mínima, termo em 128 (13 `text-2`), valor 13 `text` que quebra dentro da coluna, ação opcional à direita; hairline entre linhas, nenhuma antes da primeira nem depois da última. `Ui::DescriptionList` `:inline` num painel segue a mesma medida.
- Lista dentro de secção (membros, grupos, papéis, eventos): linha de 44, avatar de 24, hairline entre linhas, no máximo 5 visíveis e depois "Ver todos" no link da secção.
- Texto corrido de secção (o resumo de acesso, "sem grupos", a confirmação de um diálogo): `DetailPanel::Note`, 13 `text-2`, sem cartão em volta.

**Zona de risco** (`DetailPanel::DangerZone`)

- Último bloco do painel: hairline em cima e 16 de padding superior.
- Uma linha por ação, grade `auto | 1fr` com 12 de gap: à esquerda o botão com ícone e rótulo (Excluir: Perigo com `trash`; Arquivar: secundário com `archive-box`), à direita a nota 12/16 `text-2`. A nota não desce para baixo do botão (em 375 px quebra dentro da própria coluna).
- Na zona de risco, Arquivar precede Excluir quando ambas as ações estiverem disponíveis.
- Bloqueada: o botão fica desabilitado e o motivo ocupa o lugar da nota.

**Mensagens.** Dentro de cartão, secção de painel ou célula: texto direto (`DetailPanel::Note`), sem `Ui::Callout`. O erro de uma ação aparece uma vez: no controle (campo, switch, grupo de opções, com `aria-invalid` e `aria-describedby`) quando a tela tem o controle daquele erro; no toast `danger` quando não tem (`:base` sem dono, ação de lista, destroy que redireciona, limite de taxa). O `Ui::Callout` fica para o topo de página ou de formulário e para erro ou aviso que bloqueia uma ação (`danger`, `warning`).

**Separadores.** O "·" só aparece no `<title>` da aba ("Pedidos · conectar") e entre itens do mesmo tipo numa linha densa (atalhos da paleta). Nos outros lugares, a segunda informação vem depois de um gap de 12, em `text-3`, ou vira um `Ui::Badge`; em texto de locale, vírgula ou frase.

## Ações e escrita

- Ação principal da tela: botão padrão neutro. Cromático só quando o layout pedir.
- Link: `accent`, sem sublinhado; hover `accent-hover`.
- Apagar registro é imediato, com toast "Desfazer"; confirmação só para apagar estrutura (campo, tabela).
- Cabeçalho e botão em caixa de frase, sem pontuação final. Strings via `t(...)` (`en` e `pt-BR`).

## Favicon

Marcas reduzidas, sem campo. Na app a aba usa [`/icon.svg`](../../public/icon.svg) (`fill` via `prefers-color-scheme`) quando a aparência é sistema. Se a conta força claro ou escuro, a aba usa a marca reduzida plana correspondente (`/brand/logo-light-small.svg` / `/brand/logo-dark-small.svg`). Layout: [`_favicons.html.erb`](../../app/views/layouts/_favicons.html.erb).

| Arquivo | Uso |
| --- | --- |
| `/icon.svg` | Aba: marca plana, `fill` via `prefers-color-scheme` |
| `/brand/logo-light.svg` / `/brand/logo-dark.svg` | Marcas reduzidas estáticas (fonte da marca) |
| `/icon.png` | Raster claro 512 (o PNG não tem media query) |
| `/icon-dark.png` | Raster escuro 512 |
| `/apple-touch-icon.png` | iOS; marca reduzida clara, sem campo |

PNG e apple-touch ficam em `public/` para PWA e iOS; **não** entram como `rel="icon"` — o Chrome escolhe o PNG 512 e ignora o tema. Não servir o favicon com quadrado de cor atrás.

## Secções da sidebar

A navegação é a D1, estática: Home e Projects soltos no topo, depois secções de kicker mono. Tenant: **Tables** (os modelos publicados e Structure), **Team** (as áreas Access e Activity), **Configuration** (Settings). Admin: **Platform** (Organizations) e **Team**; ainda sem Configuration. O portal não tem secções. Uma **área** (`screens:`) representa várias telas: aparece quando a pessoa lê uma delas, leva à primeira que lê e é a atual em qualquer uma. Item novo de nav entra numa secção existente em `tenant_shell_layout` / `staff_shell_layout` (`TenantHelper`, `StaffHelper`), com rótulo em `app_shell.nav` (`en` e `pt-BR`) e ícone regular; **secção nova só com decisão do dono**, registrada aqui. Item sem permissão não aparece, e a secção sem item visível some.

## Flash

`notice`, `alert` e `warning` viram `Ui::Toast` `variant: :neutral` com tom `success`, `danger` e `warning` (`alert` leva `role="alert"`, os outros `role="status"`), 5 s, pausa com ponteiro ou foco e `x` para fechar. A pilha é a `div#toasts`, sempre no DOM, nos três hosts e no portal: em `md`+ no canto inferior direito (16 px das bordas, até 360 px, alinhada à direita, o mais novo embaixo); abaixo de `md`, embaixo na largura inteira. Nunca cobre a barra do topo nem as ações de um painel lateral (`data-side-panel`: `RecordPanel::Frame`, inspetor do construtor): a partir de `lg` fica à esquerda do painel aberto; abaixo, no fim da tela (os painéis têm as ações na linha do título). No construtor, com o canvas visível (`xl`+), fica no canto inferior direito do canvas (`data-toast-canvas`). Âncora CSS, e sem suporte volta ao canto. Fica no fim do `body`, depois da página, para poder se ancorar; o "Desfazer" (`flash[:undo]`) é um `Ui::Toast` com ação. As falhas da grade e do construtor de modelos usam o mesmo componente.

## E-mails transacionais

Aplique os tokens claros como estilos inline. Use URL absoluta para imagens e texto alternativo que sustente a mensagem quando o cliente bloquear a imagem ou não renderizar SVG.

## Páginas de erro estáticas

Páginas estáticas em `public/` (`400`, `404`, `406`, `422`, `500`). Mesmo stack: lockup (`/brand/full-logo-light.svg` / `/brand/full-logo-dark.svg`, **112×32**, sem encolher) + código HTTP grande + título (36 px / 400; 48 px em `sm+`) + lede (18 px / 400) + **Voltar** (preenchido neutro) e **Início** (ghost com Phosphor `arrow-up-right`). Os dois botões têm a mesma caixa que o chrome (32 px, Outfit 16 / 400). Início = `/` no host atual. Voltar = `history.back()` se o referrer for o mesmo origin; senão `/`. Tema do sistema. Copy em `en` e `pt-BR`. Não é a tela de erro tratada da plataforma.

## Landing

Redesenho definido em 2026-11-16 e entregue na onda 8: [direção e canvas](../../.agents/references/landing/README.md). Até lá, o que segue descreve a landing em produção.

Excepções e specs **só** na home pública do portal (`/`). Esta é a **exceção declarada** do lint de classes (`app/views/home/*`, `layouts/portal`, `layouts/_portal_navbar`): a landing mantém as classes daisyUI, Outfit e a paleta de hoje, com raio de 4 px e botão neutro, até ser redesenhada depois das features; a plataforma não as usa. Abaixo o que é exclusivo do marketing.

| Papel | Spec |
| --- | --- |
| Display (H1) | `.landing-display`: 40 px / `sm` 60 px (40 evita wrap das duas linhas nowrap ~390), peso 400, tracking `-0.02em` |
| Título de secção | `text-2xl` / `sm:text-3xl` (24 / 30), peso 400 — app continua em `text-xl` |
| Ritmo vertical | `--landing-section-space`: 3 rem (48 px); `lg` 5,5 rem (88 px) |
| How-it-works | Runway via ScrollTrigger end (~1,55× vh desktop e mobile); stage pinado: desktop alinhado ao conteúdo (sem forçar fold `100dvh`); mobile com motion ≈ `100svh − pin-top + section-space`; grid centrado no stage; demo e copy do beat no mesmo frame; shell partilhado `.landing-shell` (`max-w` 90 rem) com hero/nav/pricing/docs/footer; carrossel mobile: slides absolutos (activo no fluxo) — sem faixa flex 4× largura |
| Demo chrome | Top bar no mesmo pack do terminal docs (`--term-chrome`: Graphite `#333533` no claro / `#161616` no escuro); traffic lights macOS + omnibox inset `--term-bg` + hairline; back/forward ghost no tom dim; sidebar Graphite (só hairline à direita; oculta no beat API); `min-h` em `lg` 32 rem (body 24 rem) e flex-fill no stage; raio 4 px; sem shadow-lg; sem tabs Modelo/API; beat API = cliente HTTP simplificado; mobile com inset simétrico sob o pin |
| Passos | Kicker mono (`flow`/`fluxo`) + hairline; idle quieto, corpo oculto; activo: cartão `bg-base-200` + hairline `base-content/16`; `space-y-2`; mobile `<lg`: um por vez com slide horizontal |
| Hero | Superfície `base-100` contínua com a navbar; em `lg+` `min-height: calc(100dvh − 3,5 rem)` com copy centrado (`.landing-hero-main`) e bridge docked no fundo; ASCII fluido Canvas (silk/noise Ink ~12–16%, sem CRT); H1 centrado em duas linhas action (`Model once.` / `Publish REST.`, line2 peso 700); lede/CTA centrados; ponte hairline com ciclo de status + LED `primary` (sem host/GET, sem Graphite grosso); sem watermark; sem segundo lockup; footer: botão ghost “Back to top” / “Voltar ao início” (`/#product`), sem marca |
| Pricing | Ritmo split alinhado ao stage (`lg`: `24rem` \| `1fr`); pad vertical padrão `.landing-section` (`--landing-section-space`); superfície `base-100` contínua (sem banda Paper-2); ASCII `dots` esparso/fluido (glyphs ` ·•○`, silk-like + bloom no pointer, cell 20, alpha ~0.08–0.09; máscara fade topo/base; sem `border-t` para docs); esquerda kicker/título/lede/hairline; direita grelha featured-scale; Test = `bg-base-100` + borda `/25` + footer banda + badge mono; Standard = `bg-base-200` + CTA `btn-ghost` disabled “Available soon”; CTAs centrados; preço `text-3xl tracking-tight`; limites `dt` quieto / `dd` medium; mobile stack |
| Docs teaser | Superfície `base-100` contínua com pricing (sem `border-t`); mesmo split e pad vertical que pricing (`.landing-section`); esquerda kicker/título/lede/hairline + `btn-outline` disabled + `arrow-up-right`; direita terminal (`.landing-docs-term-shell`): no escuro preto/#0d0d0d; no claro Graphite/Night-3 suavizado (`#2a2b2a` + acentos muted) para menos contraste no Paper; titlebar traffic lights + `conectar` / `zsh`; ciclo GET→POST; `aria-hidden`; sem reveal; sem `#demo`; mobile stack |
| Motion | GSAP ScrollTrigger só no scrub how-it-works; hero = mask H1 (≤0,5 s) + ciclo de status (crossfade ~2,8 s) + LED ping; ASCII silk (hero) / dots (pricing) rAF ≤30 fps com pause offscreen; H1/CTA nunca `opacity: 0`; RM e `<1024` → ASCII estático e status sem ciclo animado; pricing = hover lift só no featured + CTA brightness/press (sem reveal); docs terminal = typewriter GET/POST + soft clear via Stimulus + IO (pause offscreen), RM → snapshot POST |
| Foco / navbar | Sem outline de focus na landing (skip = caixa border/bg; alvos `tabindex="-1"` e `.landing-cta` sem ring). Visitante: Criar conta desde `sm`; Entrar desde `sm` excepto `md`–`lg` (só Criar conta junto ao Download); autenticado: Dashboard desde `sm` |

## Front no monolito

Turbo / Stimulus só onde HTML não chega. Tailwind v4 e daisyUI **sem Node** no repo (ESM standalone, importmap). Sem webpack, esbuild, React ou Vue. Landing: GSAP vendored via importmap (ver overview). Identifiers, rotas e chaves JSON em inglês.
