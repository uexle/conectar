# Review

Critérios: [criteria/review.md](../criteria/review.md) e [human.md](../criteria/human.md). Contexto limpo: não leia o chat de quem construiu. O `belt.rb` recusa `human` se o seu id estiver em `builders`/`developed_by` (salvo `solo`).

## Fora da esteira

Critérios aplicados a uma PR **sem** issue `belt`: sem `claim`, `log`, `set-status`, `mark-learn`, `release`. O parecer vai como comentário na PR. A fila não se mexe.

## Passos

1. Claim já feito por quem despachou; senão `claim {n} --agent {id} --stage review`.
2. `show {n}`, `gh pr view {pr}`, `gh pr diff {pr}`. Não abra a worktree do construtor: para rodar algo, `git worktree add` numa pasta descartável fora de `.agents/worktrees/{n}` e remove no fim.
3. **Portões computacionais** (review.md § Ordem 1): `gh pr checks {pr} --watch`. Vermelho, base ≠ `develop`, sem `Closes #{n}` ou dois assuntos → blocker direto, sem revisão de mérito.
4. **Prova por item de aceite** e **falha-antes/passa-depois** (review.md § Ordem 2–3).
   **Re-revisão** (já há `## Review` no log): julga os blockers da rodada anterior e o delta desde o head que ela revisou; para o aceite que o delta não toca, cita a prova anterior. Sugestão nova não vira blocker, salvo regressão do delta.
5. **Lentes** que o diff toca (review.md § Lentes). HTML mudou → jornada no browser ou prints do head na PR.
6. Blocker → `log {n} "## Review …"` com a lista, `release`, `set-status {n} revising`.
7. Sem blocker → `set {n} --would-auto yes|no --human-reasons a,b`, `log {n} "## Review …"`, `release`, `set-status {n} human --agent {id}`. Guardrail real → `mark-learn {n}`. **Não mergeia, não corrige.**
