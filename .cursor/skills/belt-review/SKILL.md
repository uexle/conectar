---
name: belt-review
description: >-
  Independent review and test of a conectar belt GitHub issue another
  agent developed. Reads the issue and the PR, not git board files; never
  merges. Use when status is review or /belt-review.
icon: beaker
color: orange
disable-model-invocation: true
---

# Review

Critérios: [`.agents/criteria/review.md`](../../../.agents/criteria/review.md) e [human.md](../../../.agents/criteria/human.md). Recusa se `developed_by` for o teu `--agent`, excepto `solo: true`.

## Passos

1. `claim {n} --agent {id} --stage review`
2. `show {n}` + `gh pr view` / diff da `pr` no meta. Base `develop`? Um assunto? Corpo com `Closes #{n}`? Falta → blocker.
3. Testes do plano. UI: jornada real; prints da jornada têm de estar na PR. daisyUI + `style.md` se houver ERB. Ecrã irmão do mesmo host. CI `test:system` vermelho bloqueia o merge (também PR só de docs; também se o caso não toca o diff) — reproduzir, causa raiz em `testing.md`.
4. Crítica por subagente **dentro** desta etapa: ok. Não implementes o fix.
5. Blocker → `log` com lista, `release`, `set-status {n} revising`
6. Sem blocker → `set {n} --would-auto yes|no --human-reasons a,b`, `log` com o parecer, `release`, `set-status {n} human`. Se o parecer tiver um **guardrail** real, `mark-learn {n}`. **Não merges.**
