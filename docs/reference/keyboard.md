# Teclado e atalhos

Mapa único das teclas dos três hosts: convenções, teclas reservadas e, por tela, o que já existe, o que falta e a fatia que entrega. Decisão: [roadmap § Decisões do dono](../product/roadmap.md), linha "Teclado e atalhos". Contrato (onde a tecla aparece, quem pode): [behavior.md § Transversal](../product/behavior.md#transversal). Composições: [style.md](./style.md) (AppShell, Paleta de comandos, Coluna de contexto, `Ui::Kbd`). Regra para tela nova: [rules/style.md](../../rules/style.md).

Tela ou ação nova MUST atualizar a sua linha aqui na mesma PR.

## Convenções globais

| Tecla | Faz | Onde |
| --- | --- | --- |
| ⌘/Ctrl+K | Abre ou fecha a paleta | Três hosts com casca |
| `/` | Abre a paleta | Três hosts com casca |
| `G` + letra (em até 1 s depois de soltar o `G`) | Vai ao destino da sidebar (ou da paleta, para Conta) com essa letra | Três hosts com casca; tabela abaixo |
| `N` | Novo da tela (a ação principal de criar) | Tela que declara |
| `E` | Editar o que está aberto | Tela que declara |
| `C` | Copia o endereço da API da vista atual (toast confirma) | Tenant, com a permissão `api`; tabela abaixo |
| ⌘/Ctrl+S | Salva o formulário em edição | Página e painel em edição, diálogo Editar projeto e formulário de seção de configurações com botão de salvar disponível |
| Esc | Fecha diálogo, popover, painel ou paleta; em edição, descarta e volta; na seção de configurações alterada, restaura os valores renderizados | Todas |
| ⌘/Ctrl+Enter | Envia o formulário de diálogo ou painel (no painel de criação, "salvar e novo") | Diálogos e painel |
| ↑/↓ | Registro anterior/seguinte na ficha e na página; linhas na paleta e nos menus | Ficha, página, paleta, `Ui::Menu` |

Destinos de `G`:

| Letra | Tenant | Admin | Portal |
| --- | --- | --- | --- |
| `H` | Início | Início | Início |
| `P` | Projetos | — | Plano |
| `S` | Estrutura do projeto atual | — | — |
| `U` | Pessoas e acesso | Pessoas e acesso | — |
| `A` | Atividade | Atividade | — |
| `C` | Configurações | — | — |
| `O` | — | Organizações | — |
| `E` | — | — | Ambiente |
| `M` | Conta | Conta | Conta |

Regras do motor (MUST):

- Preferência "Atalhos de teclado" (Conta dos três hosts, Ligados por padrão; da pessoa no ambiente e da conta da plataforma no admin e no portal): Desligados, as teclas simples não fazem nada nem chamam `preventDefault`, e a tela não as declara (sem `aria-keyshortcuts` de uma letra, sem `Ui::Kbd` de uma letra na paleta nem na `ContextRail`); ⌘/Ctrl+K e as teclas com modificador seguem. As ações continuam na paleta, sem tecla. Vale a partir da página seguinte (salvar a preferência recarrega a Conta).
- Tecla simples (`/`, `G` + letra, letra de ação) só age com o foco fora de `input`, `textarea`, `select` e `[contenteditable]`, sem modificador (Shift só no `/`), sem diálogo ou popover aberto (inclusive a paleta; a dica `role="tooltip"` não conta) e fora de composição (IME). Fora disso a tecla é do campo.
- Destino que o usuário não vê (sem permissão; `G S` sem projeto atual) não tem tecla; `G` + letra sem destino não faz nada.
- Letra de ação: clica o elemento que a tela renderizou e declarou (`command_attributes(…, shortcut:)`), nunca monta URL. Só elementos visíveis contam: as variantes de um botão por viewport não conflitam; duas declarações visíveis com a mesma tecla, a tecla não age. `G` não é tecla de ação.
- Ação sem botão na tela (`hidden_command`: botão `hidden` com `data-command-hidden`, sem foco nem Tab): conta enquanto o lugar onde está é visível; a tecla, a linha da paleta, o `aria-keyshortcuts` e a `ContextRail` seguem; ponteiro e toque chegam pela paleta. Hoje: `C` Copiar endereço da API (decisão do dono). Nunca um botão `sr-only` que receba Tab sem aparecer (WCAG 2.4.7).
- A mesma declaração dá `aria-keyshortcuts` ao elemento, a tecla na linha de Ações da paleta e na `ContextRail` da tela. `G` + letra aparece na paleta (`Ui::Kbd` `G H`) e, com `G` armado, na sidebar ou no chip (abaixo): `aria-keyshortcuts` não descreve sequência.
- Teclas de uma tela só (↑/↓, Esc, ⌘/Ctrl+S, 1–5, Alt+↑/↓, setas da grade) ficam no controller da tela; uma tecla tem uma fonte só.

Retorno (MUST; composições em [style.md](./style.md), `Ui::Kbd` e AppShell):

- `G` armado: cada item da sidebar (e o perfil, para Conta) mostra a sua letra em `Ui::Kbd` e o resto da tela escurece levemente (véu a meia força, sem capturar o ponteiro). Fica enquanto o `G` estiver pressionado (o auto-repeat não encerra nem reinicia) e some 1 s depois de soltá-lo, com a tecla seguinte, Esc, tecla com modificador, ou ao sair da janela ou da aba. Sem sidebar visível (abaixo de `md`, ou recolhida no trilho), um chip ao pé da tela mostra `G` e os destinos disponíveis (letra e rótulo), no lugar das letras.
- Toque no alvo: ao agir por `G` + letra, `N` ou `E`, o item ou botão acionado baixa a opacidade por 150 ms, nunca com o anel de foco (a tecla não move o foco, e nada pode parecer focado). Com `prefers-reduced-motion`, nada.
- Anúncio: uma região `role="status"` (`aria-live="polite"`, só para leitor de tela, que sobrevive à visita) diz o que a tecla fez: "Indo para Projetos" no `G`, o rótulo da ação na tecla de ação ("Nova tabela").
- Tecla sem efeito (`G` + letra sem destino, letra sem ação): só encerra a sequência, sem erro, som nem anúncio.
- Confirmação por toast (copiar endereço): `Ui::Toast` renderizado num `template` e anexado a `#toasts` pelo módulo `toasts` (`showToast`), o mesmo da falha da grade. Sucesso "Endereço da API copiado"; falha "Não foi possível copiar o endereço".

Acessibilidade (WCAG 2.1.4, nível A): as teclas de uma letra (`/`, `G`, `N`, `E`, `C`) se desligam na preferência "Atalhos de teclado" (Regras do motor). Remapear teclas está fora do v1 (decisão do dono).

## Reservadas (o produto não usa)

⌘/Ctrl+L, T, W, R, F, P, D; Tab e Shift+Tab (só ordem de foco); F6; Alt+setas fora de componente que as documente; as teclas dos leitores de tela (Insert e Caps Lock como modificadores do NVDA/JAWS, Ctrl+Option do VoiceOver, letras de navegação rápida no modo de leitura). O motor MUST NOT chamar `preventDefault` nelas.

## Copiar endereço da API da vista atual

A ação "Copiar endereço da API" (sem botão na tela: linha na paleta e tecla `C`, `hidden_command`) copia o endereço absoluto, com a origem do pedido, da API equivalente à vista atual. Na grade leva os `q`, `filter[atributo][]`, `sort` e `dir` em vigor ([#542](../product/behavior.md#api-gerada)) e nenhum outro parâmetro (sem paginação, `record`, `edit`, densidade); a ação acompanha a busca, o filtro e a ordem sem recarregar. Só no tenant e com a permissão `api`; admin e portal: **sem `/api`**, sem a ação. Está declarada junto dos links da API (topo da grade, bloco API da página do registro e da home do projeto) e nas ações do cabeçalho de pessoas, grupos e papéis (lista, ficha, página), do painel do registro e da Conta. Uma ação `C` por vez: com o painel aberto, a da lista sai e o `C` é o do registro.

| Vista web (tenant) | Endereço da API |
| --- | --- |
| Grade `/{p}/{m}` (com `q`, `filter`, `sort`, `dir`) | `/api/projects/{p}/{m}` com os mesmos parâmetros |
| Registro (painel `?record={id}` ou página `/{p}/{m}/{id}`) | `/api/projects/{p}/{m}/{id}` |
| Home do projeto `/{p}` | `/api/projects/{p}` |
| `/users` (+ ficha) | `/api/users` (`/api/users/{id}`) |
| `/groups` (+ ficha) | `/api/groups` (`/api/groups/{identifier}`) |
| `/roles` (+ ficha) | `/api/roles` (`/api/roles/{identifier}`) |
| Conta `/account` | `/api/account` |

## Por tela

Colunas: **Existe** (em `develop`), **Necessário** (o que a fatia entrega), **Desejado** (sem prazo ou dependente), **Fatia**. Toda tela com casca herda as convenções globais (⌘/Ctrl+K, `/`, `G` + letra), entregues na #535. "Na paleta" = ação declarada, sem tecla.

### Portal (`conectar.localhost`)

| Tela | Existe | Necessário | Desejado | Fatia |
| --- | --- | --- | --- | --- |
| Início / assistente `/dashboard` | Enter dos formulários; Esc | Globais (`/`, `G`); assistente sem tecla de ação | — | #535 |
| Ambiente `/dashboard/organization` | ⌘/Ctrl+K; Abrir ambiente e Copiar endereço do ambiente na paleta | — | — | #547 |
| Plano `/dashboard/plan` | Teclas globais da casca | — | — | #547 |
| Conta `/dashboard/account` | Enter dos formulários; preferência Atalhos de teclado (#543); ⌘/Ctrl+S e Esc na seção em edição | — | — | #547 |
| Landing `/` | Tab e Enter nativos | Sem casca: sem paleta nem `G`; só Enter nativo | — | #536 |
| Guia `/docs` | Navegação do guia (`Ui::GuideNav`: setas, Enter); moldura pública: menu abaixo de `md` (`<dialog>`, Esc fecha e o foco volta ao botão), tema e idioma em botões de formulário | Sem casca: sem paleta nem `G`; só Enter nativo | — | #538 |
| Autenticação (login, cadastro, senha, código) | Enter nativo; `Ui::CodeInput` (dígito, Backspace, colar) | Sem casca; só Enter nativo | — | #537 |

### Admin (`admin.*`)

| Tela | Existe | Necessário | Desejado | Fatia |
| --- | --- | --- | --- | --- |
| Início `/` | ⌘/Ctrl+K; fila de criação, todas as organizações e toda a atividade na paleta | — | — | #535 |
| Organizações: lista `/organizations` (abas) e ficha `?record=` | Abas ←/→; ficha ↑/↓, Esc, Abrir página e Ver dono na paleta | — | — | #547 |
| Organização `/organizations/:id` | Esc; Ver dono na paleta | — | — | #547 |
| Pessoas e acesso: `/users`, `/groups`, `/roles` (lista e ficha) | Ficha ↑/↓, Esc; diálogo ⌘/Ctrl+Enter, Esc; `N` Adicionar pessoa / Novo grupo / Novo papel; Editar, Abrir página e, na pessoa, Definir senha / Nova senha na paleta da ficha | — | — | #547 |
| Papel: página `/roles/:id` | `E` Editar (fonte única: `shortcut:`, #535), Esc | — | — | #535 |
| Papel: edição `/roles/:id/edit` | 1–5 (perfil da linha), ⌘/Ctrl+S, Esc | — | — | — |
| Pessoa e grupo: página `/users/:id`, `/groups/:id` | Esc; `E` Editar | — | — | #547 |
| Atividade: `/audit`, `/emails` (lista, ficha, página) | Ficha ↑/↓, Esc; Abrir registro e Abrir página na paleta da ficha | — | — | #547 |
| Conta `/account` | Enter dos formulários; preferência Atalhos de teclado (#543); ⌘/Ctrl+S e Esc na seção em edição | — | — | #547 |

### Tenant (`{slug}.*`)

| Tela | Existe | Necessário | Desejado | Fatia |
| --- | --- | --- | --- | --- |
| Início `/` | `N` Novo projeto (sempre que `projects:create` e o plano permitem, com um ou mais projetos); Adicionar pessoa e Ver na Atividade na paleta | — | — | #535 |
| Projetos `/projects`, `/projects/:id`, edição | Ficha ↑/↓, Esc e Abrir página na paleta; `N` Novo projeto; `E` Editar; ⌘/Ctrl+S, ⌘/Ctrl+Enter e Esc no diálogo Editar | — | — | #547 |
| Home do projeto `/{p}` | `N` Nova tabela (com permissão de modelar); `C` Copiar endereço da API; Referência da API e Ver na Atividade na paleta | — | — | #535; copiar: #543 |
| Estrutura `/{p}/models` | ⌘/Ctrl+K; `N` Nova tabela | — | — | #547 |
| Construtor `/{p}/models/:id` | Esc; Alt+↑/↓ (ordem do campo); `N` Adicionar campo; Ver dados e Publicar na paleta | — | — | #547 |
| Grade `/{p}/{m}` | Setas, Home/End, Enter, Espaço, Tab e Esc na célula; `N` Novo registro; `C` Copiar endereço da API da vista (#543) | — | — | #547 |
| Painel do registro `?record=`, `new`, `edit=1` | ↑/↓, Esc, ⌘/Ctrl+Enter; `E` Editar, ⌘/Ctrl+S; `C` Copiar endereço da API do registro (#543); Abrir página na paleta | — | — | #547 |
| Página do registro `/{id}`, `/new`, `/{id}/edit` | ↑/↓, `E` (fonte única: `shortcut:`, #535), ⌘/Ctrl+S, Esc; `C` Copiar endereço da API do registro | — | — | #535; copiar: #543 |
| Referência da API `/{p}/{m}/api(/:section)` | Navegação do guia; seções visíveis e Voltar à grade na paleta | — | — | #547 |
| Pessoas e acesso (`/users`, `/groups`, `/roles`, ficha, página, edição) | Como no admin (inclui `N`, `E` e 1–5 do papel); `C` Copiar endereço da API (#543) | — | — | #547 |
| Atividade `/audit`, `/emails` | Ficha ↑/↓, Esc; Abrir registro e Abrir página na paleta da ficha | — | — | #547 |
| Configurações `/settings` | Abas ←/→ abaixo de `xl`; ⌘/Ctrl+S e Esc na seção em edição | — | — | #547 |
| Conta `/account` | Enter dos formulários; preferência Atalhos de teclado; `C` Copiar endereço da API (#543); ⌘/Ctrl+S e Esc na seção em edição | — | — | #547 |
| 403 e 404 na casca | ⌘/Ctrl+K (o 404 mostra) | — | — | #535 |

### Desejado sem fatia

| Atalho | Onde | Versão |
| --- | --- | --- |
| `?` abre um diálogo de ajuda com as teclas da tela | Três hosts com casca | V1.x |
| Personalizar teclas pelo usuário | — | Fora do v1 |
