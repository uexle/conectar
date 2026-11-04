# Sessão local no Codex

Leia o [adaptador Codex da belt](../../belt/references/codex.md) para primitivas, modelos, worktrees, supervisão e permissões. O procedimento continua em `belt-local.md`.

- A sessão do dono conserva o modelo escolhido por ele; não altere suas configurações globais. Se a etapa exigir outro nível, delegue com contexto limpo quando o playbook permitir ou explique a escolha necessária.
- Revisor: `spawn_agent` com `fork_turns: "none"`, id novo e prompt de `belt-lead`, modelo/esforço do nível de review. Nunca reutilize o construtor nem forneça o histórico deste chat.
- Delegação de develop após fechar a spec usa o mesmo contrato. A reserva `hold` continua pertencendo à sessão local.
- Sem delegação disponível, entregue o prompt para outra sessão; não se autorrevise. Para CI, use processo assíncrono e consulte `pr-state` após a conclusão.
