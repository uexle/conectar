---
name: belt-review
description: >-
  Independent review and test of a conectar belt GitHub issue another
  agent developed. Reads the issue and the PR, not git board files; never
  merges. Use when status is review or /belt-review. Also for a PR with
  no belt issue: same criteria, no claim.
icon: beaker
color: orange
disable-model-invocation: true
---

# Review

Critérios: [`.agents/criteria/review.md`](../../../.agents/criteria/review.md) e [human.md](../../../.agents/criteria/human.md). Recusa se `developed_by` for o teu `--agent`, excepto `solo: true`.

## Fora da esteira

Podes aplicar os critérios a uma PR **sem** issue `belt`. Não `claim`, `log`, `set-status`, `mark-learn` nem `release`. Não abras `/belt`. `Closes #n` não se aplica. As três frentes e os prints na PR continuam. A fila não se mexe.

PR da esteira **tem** issue aberta e `Closes #n`. Sem issue: ou a abertura falhou, ou não é da fila — neste segundo caso, só este modo.

## Passos

1. `claim {n} --agent {id} --stage review`
2. `show {n}` + `gh pr view` / diff da `pr` no meta. Base `develop`? Um assunto? Corpo com `Closes #{n}`? Falta → blocker.
3. Três frentes (review.md): código, testes do plano + `test:system`, jornada no browser se HTML. Subagentes ok. Prints da jornada **na PR** (código actual). daisyUI + `style.md` se houver ERB. Ecrã irmão do mesmo host. CI `test:system` vermelho bloqueia o merge (também PR só de docs; também se o caso não toca o diff) — reproduzir, causa raiz em `testing.md`.
4. Crítica por subagente **dentro** desta etapa: ok. Não implementes o fix — blocker vai a `revising` (outro agente).
5. Blocker → `log` com lista, `release`, `set-status {n} revising`
6. Sem blocker → `set {n} --would-auto yes|no --human-reasons a,b`, `log` com o parecer, `release`, `set-status {n} human`. Se o parecer tiver um **guardrail** real, `mark-learn {n}`. **Não merges.**
