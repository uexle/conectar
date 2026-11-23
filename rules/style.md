# Estilo

Identidade oficial: [docs/reference/style.md](docs/reference/style.md) e o espécime [docs/reference/preview.html](docs/reference/preview.html). Logos só em `public/brand/`. Não inventar cor, tipo, raio, ícone ou chrome.

Componentes HTML: `Ui::` de [style.md § Componentes](docs/reference/style.md#componentes); a view só usa utilitários de layout. daisyUI 5 é só a base dos primitivos `Ui::` (dentro de `app/components/`) e da landing. Botão padrão: neutro; cromático só quando pedido. Sem Node; plugin standalone em `app/assets/tailwind/`.

**Sidebar:** item novo de nav do tenant ou do admin entra numa secção existente de [style.md § Secções da sidebar](docs/reference/style.md#secções-da-sidebar); secção nova só com decisão do dono. O portal não tem secções.

**Teclado:** tela ou ação principal nova registra a ação na paleta (`command_attributes`) e, quando o [mapa](docs/reference/keyboard.md) prevê tecla, a tecla pelo `shortcut:` (nunca um listener próprio para a mesma tecla); a PR que cria ou muda a tela atualiza a linha dela em `keyboard.md`.

Wrapper de campo é `Ui::Field`; view nova não usa classe de cor, borda, raio, tipo nem daisyUI (o lint `test/views/ui_class_lint_test.rb` falha) — [ADR 0009](docs/architecture/decisions/0009-biblioteca-de-componentes.md).
