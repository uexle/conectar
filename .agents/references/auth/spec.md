# Spec de design — autenticação

Spec **aprovada pelo dono em 2026-11-17** para a issue de construção. O desenho aprovado é o [canvas](./README.md#canvas) e o export em [`target/`](./target/); esta spec resume o que ele decide. Fora daqui valem o [style.md](../../../docs/reference/style.md) (tokens `--ui-*`, § Autenticação, movimento) e a [spec da landing](../landing/spec.md) (faixa graphite, ASCII, critérios). Comportamento, rotas e regras não mudam: [behavior.md](../../../docs/product/behavior.md) § Credencial, Código por e-mail, Google.

## Mapa de leitura

| Precisa de | Seção | Prancheta |
| --- | --- | --- |
| Por que mudar | [Diagnóstico](#diagnóstico) | `Main` |
| A moldura de toda tela | [Página](#página) | `AltA`, `Pecas` |
| O que muda por host | [Por host](#por-host) | `AltA`, `Escuro` |
| Telas, estados e copy | [Telas e estados](#telas-e-estados) | `Fluxo`, `Estados` |
| Componentes alterados | [Peças](#peças) | `Pecas` |
| Animação entre passos | [Transições](#transições) | `Fluxo` (players), `Pecas` § 07 |
| 375 px | [Mobile](#mobile) | `Mobile` |

## Diagnóstico

A tela de hoje (coluna de 400 px com `AuthCard` centrado no vazio) é correta e acessível, mas genérica. Ela rompe com a landing, quase não distingue portal, tenant e admin, não mostra em que passo do cadastro a pessoa está e deixa o desktop vazio.

## Página

**Painel dividido** nos três hosts e nos dois temas.

- **Metade esquerda (papel).** Módulos de hairlines `border` discretas: faixa de 64 px no topo, com a logo da plataforma à esquerda (sempre, nos três hosts) e, só no portal, "Voltar ao site" à direita. Abaixo, um módulo central de 496 px (formulário de 400 px com 48 px de cada lado) entre duas hairlines verticais. Embaixo, uma faixa vazia de 64 px; marcas `+` nos cruzamentos. **Sem ASCII** nesta metade.
- **Formulário sem cartão.** Pousa direto no papel: sem `surface` nem hairline em volta. Título 24/600, texto de apoio 13 `text-2`. Campos `Ui::Field` e botão primário neutro escuro de 40 px na largura toda, alternativas em secundário sob "ou", rodapé centrado.
- **Metade direita (faixa graphite).** Textura ASCII "grade de dados" (variante C da landing) e uma janela de produto por host. É decorativa: `aria-hidden`.
- **Só o que vai para produção.** Sem rótulos de exemplo, linha de fatos do domínio, rodapé com host, idioma ou tema, nem host repetido.

## Por host

| Host | Título | Painel direito |
| --- | --- | --- |
| Portal | "Entrar" / "Criar conta" (locales atuais) | Entrar: janela da grade de Pedidos, com a célula de status que acabou de mudar em mostarda (1,2 s). Cadastro: trecho da API, sem mostarda; troca por cross-fade |
| Tenant | "Entrar em {nome}", **sem avatar** nem host no formulário | Janela "Atividade" do ambiente com as entradas recentes; a mais nova tem o toque mostarda. Não repete o nome |
| Admin | "Entrar no painel de controle", **sem `shield` nem kicker "Administração"**; apoio "Acesso da equipe do conectar." | Janela "Provisionamento": árvore em caracteres dos ambientes com barra de progresso e as fases do locale `provisioning.phases` |

O cabeçalho de ambiente com avatar e o kicker do admin descritos no `style.md` § Autenticação saem. Os dados dos painéis são fictícios e fixos (Loja Aurora), como na landing: o painel não lê dados do tenant.

## Telas e estados

As mesmas telas e rotas de hoje, sem mudança de comportamento. Copy dos locales atuais, salvo a do admin acima e "Abrindo o Google…".

| Tela | Estados desenhados |
| --- | --- |
| Entrar (3 hosts) | Padrão; erro de credencial (portal e admin); tenant sem senha (código e/ou Google como corpo, sem "ou"); tenant só Google |
| Entrar com código: pedir e digitar | Padrão; indisponível (`info`); código inválido; reenvio em contagem e liberado |
| Criar conta e código do cadastro | Portal completo; tenant só com Google; cadastro desligado (`info`) |
| Esqueci → confirmação neutra → nova senha | Padrão; erro de confirmação |
| Passagem Google | Loader braille `⠋⠙⠹` e "Abrindo o Google…", com o botão de fallback; a única animação contínua do formulário |
| Reautenticação | Motivo no texto de apoio; `SegmentedControl` Senha / Código; código enviado; erro |
| Toast | `rate_limited` |

**Indicador de passo** no cadastro do portal: kicker mono `01 Conta ── 02 Código ── 03 Ambiente`, com quadrado mostarda no passo atual e check nos feitos. Continua no assistente de provisionamento do dashboard. É separável: pode entrar na mesma issue ou noutra.

## Peças

- **`AuthCard`** vira a moldura da página dividida (ou um componente de layout novo): o formulário perde o cartão e o cabeçalho por host.
- **`Ui::CodeInput`:** células de 48 px de altura dividindo a coluna, Geist Mono 20 px. O código inválido aparece como erro do componente, logo abaixo das células, em vez do flash de hoje.
- **Indicador de passo** e **painel graphite** (quatro variações: grade, API, atividade, provisionamento): ver `Pecas`.

## Transições

Entre telas que continuam o mesmo fluxo: e-mail → código; criar conta → código → assistente; esqueci → confirmação → nova senha; entrar → passagem Google; reautenticação.

- Logo, hairlines, indicador de passo e painel direito **ficam parados**; só o bloco do formulário troca.
- O bloco sai em 90 ms e entra em 130 ms, com fade e deslocamento de 12 px na curva do `style.md`. Avançar desliza para a esquerda; voltar, para a direita.
- O painel do portal troca grade ⇄ API por cross-fade ao entrar e sair do cadastro. Na ida ao assistente o painel recolhe para a direita em 250 ms.
- Login → casca: transição `shell` do `style.md`, sem mudança.
- `prefers-reduced-motion`: só fade. ASCII até 30 fps, pausado com a aba oculta, estático com movimento reduzido.

## Mobile

Uma coluna, lateral 16 px. **Faixa graphite de 96 px** no topo com ASCII e a logo; **sem** "Voltar ao site" e sem o painel direito. Campos e botões com 44 px, pela regra de toque do `style.md` abaixo de `sm`. O formulário começa no topo para o teclado não cobrir o botão. `CodeInput` com `inputmode="numeric"` e `autocomplete="one-time-code"`.

## Qualidade

WCAG 2.2 AA, com contraste AA também sobre graphite; foco visível; claro e escuro por `data-theme` (no escuro o painel usa o lockup escuro colorido); 375–1440 px sem scroll horizontal; nenhuma imagem raster.

## Ao construir

A PR leva ao `style.md` § Autenticação a moldura, as peças e as transições aprovadas, e remove o cabeçalho de ambiente e o kicker do admin. Os testes de sistema das telas de auth continuam valendo: o comportamento não muda.
