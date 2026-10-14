---
name: belt-develop
description: >-
  Implements one conectar belt GitHub issue against its acceptance
  criteria; opens a PR to develop; hands off to review on the issue. Use
  for status ready/developing/revising or /belt-develop. Does not store
  the spec in git.
icon: code
color: green
disable-model-invocation: true
---

# Develop

Critérios: [`.agents/criteria/develop.md`](../../../.agents/criteria/develop.md). Rails/testing/infra/style/daisyUI/`behavior.md` como nas outras PRs. Não faz merge. Não substitui `/belt-review`.

## Passos

1. `show {n}`. Aceite vazio → não codes; manda para specify.
2. `claim {n} --agent {id} --stage developing` (ou `revising`). Se o `next` veio de `human` (`reason: human requested changes`), `--stage revising`.
3. Branch: se o meta já tiver `branch`/`pr` (`revising`, inclusive bounce humano), continua nessa branch e nessa PR. Senão, a partir de `origin/develop`: `feat|fix|chore|docs/{n}-…`. Working tree sujo ou outro develop: `git worktree add .agents/worktrees/{n} -b … origin/develop`.
4. Só o aceite. Em `revising` da review do agente: só o log da review. Bounce humano: Request changes, threads da PR, e comentários que começam por `revise` depois de `human` — não o parecer do agente.
5. Testes do plano, **incluindo** `bin/rails test:system` (sempre, inclusive PR só de docs/processo; o CI corre; o pre-push não). Self-check em develop.md. Causa raiz + correlatos da mesma regra. UI: jornada real e prints **na PR** (`gh pr edit --attach`; viewport 320 sem `captureBeyondViewport` se a navbar for sticky). Sem esses prints se HTML mudou → não passo 7. Utilitário Tailwind novo: `bin/rails tailwindcss:build` se o watcher não o viu.
6. PR para `develop`. Corpo com **`Closes #{n}`** (keyword GitHub; só `#n` não fecha a issue). `set {n} --pr URL --branch NAME --developed-by {id}`
7. `log {n} "…"`, `release --agent {id}`, `set-status {n} review` (HTML mudou e a PR ainda não tem prints → não passes a `review`). Se o log ou a issue tiverem um **guardrail** real, `mark-learn {n}`. Para.

Nenhum ficheiro `.agents/board/` na PR.
