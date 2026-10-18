# Estilo

Seguir [docs/reference/style.md](../docs/reference/style.md) e [docs/reference/preview.html](../docs/reference/preview.html). Logos só em `public/brand/`. Não inventar cor, tipo, raio, ícone ou chrome.

Componentes HTML: daisyUI 5. Ao escrever ou mudar views e layouts, seguir [.agents/references/daisyui/](../.agents/references/daisyui/). A identidade de `docs/reference/style.md` manda sobre o default da biblioteca. Botão padrão: neutro (`bg-base-content`); secundário: `btn-outline`; cromático (`btn-primary`) só quando pedido. Sem Node; plugin standalone em `app/assets/tailwind/`.

Quando o mesmo markup servir várias telas, extrair partial ou layout. Não extrair uso único, variação de uma tela só, nem wrapper genérico de campo.
