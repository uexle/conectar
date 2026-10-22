# Estilo

Identidade oficial: [docs/reference/style.md](docs/reference/style.md) e o espécime [docs/reference/preview.html](docs/reference/preview.html). Views de hoje (sem a flag "nova interface"): [docs/reference/legacy-shell.md](docs/reference/legacy-shell.md) até a fase que as substitui; não misturar as duas numa tela. Logos só em `public/brand/`. Não inventar cor, tipo, raio, ícone ou chrome.

Componentes HTML: daisyUI 5. Ao escrever ou mudar views e layouts, seguir [.agents/references/daisyui/](.agents/references/daisyui/). Na casca atual, `legacy-shell.md` manda sobre o default da biblioteca; na nova, o daisyUI só entra dentro de `app/components/`. Botão padrão: neutro (`bg-base-content`); secundário: `btn-outline`; cromático (`btn-primary`) só quando pedido. Sem Node; plugin standalone em `app/assets/tailwind/`.

**Sidebar:** item novo de nav do tenant ou do admin (exceto Home e Projects) entra numa secção existente de [legacy-shell.md § Secções da sidebar](docs/reference/legacy-shell.md#secções-da-sidebar-onde-entra-um-item-novo); secção nova só com decisão registada nessa tabela. O portal não tem secções.

Casca atual: quando o mesmo markup servir várias telas, extrair partial ou layout; não extrair uso único, variação de uma tela só, nem wrapper genérico de campo. Casca nova: componentes `Ui::` ([style.md § Componentes](docs/reference/style.md#componentes)); aí o wrapper de campo é `Ui::Field`, e view nova não usa classe de cor, borda, raio, tipo nem daisyUI (o lint `test/views/ui_class_lint_test.rb` falha) — [ADR 0009](docs/architecture/decisions/0009-biblioteca-de-componentes.md).
