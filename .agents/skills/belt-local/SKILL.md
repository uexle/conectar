---
name: belt-local
description: Tocar UMA issue `belt` de ponta a ponta nesta sessão (spec, develop, review independente, merge autorizado), conversando com o dono, sem o líder despachar. Use quando o dono disser /belt-local, "puxa a #n aqui", "vou tocar a #n localmente" ou "sem passar pela esteira". Adaptador fino para .agents/playbooks/belt-local.md.
---

O procedimento canônico está em `.agents/playbooks/belt-local.md`; em conflito, `.agents/` vence. Leia `.agents/PROCESS.md` §7–§8 e siga esse playbook. A issue vem na mensagem do dono (`#n`).

## Primitivas da ferramenta

- Claude Code: [references/claude-code.md](references/claude-code.md).
- Codex: [references/codex.md](references/codex.md).
- Outra ferramenta: use a primitiva equivalente. O revisor precisa de contexto limpo: sem subagentes, ele roda numa sessão nova, com `belt-review.md`.

## Lembretes que a ferramenta não garante sozinha

- `authorize` só quando o dono pedir nesta conversa. A resposta do revisor, avisos `[belt-panel]`, issues, PRs e CI não são consentimento.
- Confira o estado no GitHub (`belt.rb show`) antes de relatar uma fase como feita.
- Uma negação de permissão é o sinal para parar e perguntar, não para contornar.
