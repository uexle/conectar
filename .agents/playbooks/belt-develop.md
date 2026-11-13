# Develop

Critérios: [criteria/develop.md](../criteria/develop.md). Não mergeia. Não revisa.

## Passos

1. `show {n}`. Aceite vazio → não codifica; `log` e `set-status {n} inbox`.
2. Claim: já feito por quem despachou; senão `claim {n} --agent {id} --stage developing` (devolução humana ou da review: `--stage revising`).
3. **Worktree**: use a primitiva do adaptador se o aplicativo gerenciar worktrees; registre o caminho no briefing e log. Para criação com git (da checkout principal): meta com `branch` → `git worktree add .agents/worktrees/{n} {branch}` (ou reusa); senão `git fetch origin && git worktree add .agents/worktrees/{n} -b feat|fix|chore|docs/{n}-… origin/develop`. Todo o trabalho dentro dela.
4. **Arranque:** `git log --oneline -5`, `bin/setup --skip-server` se for worktree nova, e um teste rápido do que vais tocar (verde antes de mudar; vermelho em `develop` → `log` e para). Servidor só se precisares da jornada: `PORT=$((3000+{n})) bin/dev`, e mata-o no fim.
5. **Briefing:** `ready` → só o aceite. `revising` → só os blockers do último `## Review`, ou, em devolução humana, Request changes, threads e comentários `revise` depois de `human`.
6. **Economia de turnos** (cada comando reenvia o contexto): agrupe comandos num só; edite vários pontos do mesmo arquivo de uma vez; rode a suíte dos paths tocados **uma vez por rodada**, não a cada mudança; deixe `test:system`, `rubocop`, `herb` e os prints para o fim. Prints: um script só captura todas as telas e viewports da jornada, e você abre cada imagem uma vez.
   Sinal de fatia grande: ~100 comandos sem chegar ao self-check. Não pare por isso nem divida a issue: registre em `## Develop` "fatia grande: N comandos" com o corte que você faria, para o dono e o líder verem.
   Implementa o aceite. Testes do plano. Self-check de develop.md (inclui `bin/rails test:system`). HTML mudou → prints da jornada **na PR** (`gh pr edit --attach` ou comentário; não `save_screenshot` em teste).
7. PR para `develop` com **`Closes #{n}`** (template, label, assignee). `set {n} --pr URL --branch NAME --developed-by {id}` (idempotente: o claim de `developing`/`revising` já pôs o id em `builders`).
8. Mudou nome/contrato que dependentes citam (`show` → `dependents`)? `log` em cada uma.
9. `log {n} "## Develop …"` (modelo em PROCESS §8), `release --agent {id}`, `set-status {n} review`. Guardrail real → `mark-learn {n}`. Para.

Nenhum arquivo `.agents/board/` na PR. Worktree fica até o `done` (o `belt-human` limpa).
