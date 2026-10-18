# Esteira

Seguir [.agents/README.md](../.agents/README.md) e [.agents/PROCESS.md](../.agents/PROCESS.md).

Quando o utilizador disser esteira, `/belt`, próxima demanda, ou pedir o board: seguir o playbook [.agents/playbooks/belt.md](../.agents/playbooks/belt.md). Etapas manuais: playbooks `belt-intake`, `belt-specify`, `belt-develop`, `belt-review`, `belt-human`. Learn em lote (manual): [.agents/playbooks/belt-learn.md](../.agents/playbooks/belt-learn.md) (label `learn:pending`).

A demanda (spec, estado, claim, log) é a issue `belt`, não ficheiros no git. Um tick = uma etapa; o loop rearma sozinho até a pessoa dizer para. `ruby .agents/scripts/belt.rb next --agent {id}`. Merge para `develop` só com `pr_action` `merge`/`finalize` (Approve, `merge:ok`, ou PR já mergeada). No `done`, apagar worktree e branch da demanda. Com a esteira parada, o merge no GitHub não põe `status:done`. Devolver de `human`: Request changes, label `revise`, ou comentário `revise` → `revising`. Nunca `main`/`deploy`. Não commitar spec. PR sem issue `belt`: critérios de review sem claim; não puxar o loop da esteira.
