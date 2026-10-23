# 0009 — Biblioteca de componentes e fundação da nova interface

Programa #205 (revisão da plataforma, fase F0); fatia #213. Identidade, tokens e componentes: [style.md](../../reference/style.md). Casca de hoje, que sai na F8: [legacy-shell.md](../../reference/legacy-shell.md). Stack: [overview.md](../overview.md).

## Contexto

As views de hoje repetem classes de cor, borda e tipo em cada tela (`legacy-shell.md` as descreve), e a regra "sem wrapper genérico de campo" impede abstrair o que se repete. A nova identidade pede um conjunto de primitivos `Ui::` que as telas só compõem, com tokens claro/escuro como única fonte de cor, tipo, raio, camada e movimento. A [gem nova exige ADR](../overview.md#stack), e não há Node: a solução tem de caber em Rails, Tailwind standalone e importmap.

## Decisão

- **ViewComponent para os primitivos `Ui::` e Lookbook como catálogo.** `view_component` entra no Gemfile; `lookbook` só no grupo `development`, montado em `/lookbook` **no host do portal** e só em development (rota condicionada a `Rails.env.development?`). Os previews ficam em `test/components/previews/` e renderizam no layout `component_preview`, que já nasce com `data-ui`. O catálogo da F0 mostra os fundamentos (cor, tipo, raio, elevação, logos) nos dois temas; os componentes entram na F1.
- **Tokens `--ui-*` em `app/assets/tailwind/ui-tokens.css`.** Cada token é declarado **uma vez** com `light-dark()`, seguindo o `color-scheme` que o daisyUI já define para sistema, claro e escuro forçados. Alimentam os utilitários do Tailwind (`bg-ui-surface`, `text-ui-body`, `rounded-ui-md`, `shadow-ui-1`) e, só sob `html[data-ui]`, as variáveis do tema daisyUI. Um teste mantém a tabela de [style.md § Cor](../../reference/style.md#cor) igual ao CSS.
- **Violeta nos dois temas; mostarda só como marca.** `accent` é o violeta da logo (mais claro no escuro). `brand` nunca indica status nem vira texto sobre fundo claro; `success`, `warning` e `danger` têm cor própria. A casca de hoje (Mustard no escuro) fica como está até sair.
- **Geist na interface e Geist Mono nos identifiers, com números tabulares**, via Google Fonts, carregados só com a flag ligada. Cal Sans continua só na logo.
- **daisyUI continua, como base dos primitivos, só dentro de `app/components/`.** As telas da casca nova não usam classe de cor, borda, raio, tipografia, sombra nem componente daisyUI; só layout (`flex`, `grid`, `gap-*`, larguras). Sair do daisyUI fica para depois, sem prazo.
- **A regra contra wrapper genérico de campo é revogada para a casca nova**: `Ui::Field` é o wrapper. Ela segue valendo para a casca atual ([legacy-shell.md](../../reference/legacy-shell.md), [rules/style.md](../../../rules/style.md)).
- **A flag é variável de ambiente, por servidor.** `NEW_INTERFACE=1` liga a casca nova; sem ela, nenhuma tela muda (sem `data-ui`, sem Geist). Não é por conta nem por organização: o mecanismo de configurações do [ADR 0007](./0007-configuracoes.md) só chega no R4. Na F0 o padrão é o legado; a F2, quando a casca nova existir, inverte o padrão (nova sempre, `LEGACY_INTERFACE=1` volta à antiga) e a F8 remove a variável.
- **Um teste de lint com baseline que só desce** (`test/views/ui_class_lint_test.rb`) varre `app/views/**/*.erb` atrás daquelas classes. View nova começa em zero; a contagem das antigas não sobe, e a baseline é baixada quando uma view migra.

## Consequências

- Um agente não deve acrescentar classe de cor, borda, raio, tipografia ou daisyUI a uma view da casca nova, nem subir a baseline do lint: o que falta é um `Ui::` componente, ou um token.
- Não deve declarar cor, raio ou sombra fora de `ui-tokens.css` (hex solto, utilitário de cor do Tailwind), nem duplicar um token por tema: o `light-dark()` é a duplicação evitada.
- Não deve "corrigir" a coexistência das duas cascas: durante F0–F7 o daisyUI tem dois temas (`conectar`/`conectar-dark` e o remapeado sob `data-ui`) e Outfit e Geist convivem; a F8 apaga a antiga.
- O Lookbook não existe em produção; a rota de catálogo só é declarada em development.
- `light-dark()` exige um navegador de 2024 em diante (Chrome 123, Firefox 120, Safari 17.5). O produto já usa recursos CSS dessa idade (âncora, `color-mix`); a F8 audita o piso de suporte.

## Alternativas rejeitadas

- **Partials e helpers por componente.** Sem contrato de parâmetros, sem preview e sem teste isolado; foi o que produziu a repetição de hoje.
- **Phlex.** Boa API, mas fora do ERB do projeto (`herb`, `reactionview`) e sem catálogo comparável ao Lookbook.
- **Storybook ou Histoire.** Pedem Node.
- **Tema daisyUI novo em vez de remapear por `data-ui`.** Só um tema pode ser `default` e um `prefersdark`; os dois já são os da casca atual.
- **Um valor por tema, escrito duas vezes.** O `light-dark()` evita a divergência entre os blocos.
- **Flag por usuário ou por organização.** Por usuário contraria o ADR 0007 (preferência de pessoa fica nas colunas do usuário e exigiria migration em dois bancos); por organização depende do R4.
