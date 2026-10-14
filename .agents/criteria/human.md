# Critérios — revisão humana

`human_merge: required` em todas as issues. A review **classifica** `would_auto` no meta; **não** faz merge. O merge para `develop` (e o `done`) é a skill `belt-human`, depois da tua autorização.

## A tua autorização (uma chega)

- Merge da PR no GitHub, **ou**
- Review Approve na PR (se não fores o autor — o GitHub bloqueia self-approve), **ou**
- Label `merge:ok` na issue ou na PR (o caminho neste repo, um operador)

Sem um destes, `next` não puxa merge. Tu não precisas de `set-status done` se o `/belt` estiver a correr: o bot faz `finalize`. Merge com a esteira parada fecha a issue no GitHub (`Closes #n`) e deixa `status:review` até o próximo `/belt` ou o início de `/belt-learn`.

## Devolver à esteira (uma chega)

Enquanto a issue está `human`, podes mandar corrigir de novo. `next` puxa `belt-develop` (`revising`):

- **Request changes** na PR (os comentários dessa review são o briefing), **ou**
- Label `revise` na issue ou na PR (o par de `merge:ok`), **ou**
- Comentário na issue ou na PR cuja primeira linha começa por `revise` (o resto do comentário, e as threads da PR, são o briefing)

Um comentário sem esse sinal não devolve sozinho (pergunta ou nota não entram na fila). Bounce ganha a Approve/`merge:ok` na mesma janela. O `claim --stage revising` tira a label `revise`. Um Request changes antigo, anterior a esta passagem por `human`, não conta.

## O bot faz

- `pr_action finalize` — PR já mergeada → `status:done` (+ `learn:pending` se ainda faltar). Remove a worktree `{n}` **e** a branch da demanda (remota e local). Nunca `develop` / `deploy` / `main`.
- `pr_action merge` — autorizado, base `develop`, mergeable → `gh pr merge --merge --auto`
- `pr_action conflicts` — autorizado mas `CONFLICTING` → merge de `origin/develop` na branch, push, fica `human` para o CI

Nunca `main` nem `deploy`. `would_auto` não autoriza merge.

## Sempre `would_auto: no` (críticos — não relaxar sem decisão tua explícita sobre esta lista)

- Autenticação, autorização, isolamento de tenant, credenciais, JWT/Basic, CSRF
- Contrato público (`behavior.md`, envelope `/api`, status HTTP, identificadores)
- CI, Kamal, branches `deploy`/`main`, secrets, hooks de git
- Destruição de dados, migration irreversível, mudança de PK/identifier
- Novo host, nova identidade, nova persistência
- A própria esteira (skills, PROCESS, always-apply rules)

## `would_auto: no` também se (base para avaliar depois)

- Houve blocker de review e uma ronda de `revising`
- UI nova ou jornada alterada sem evidência de fluxo (jornada não percorrida; prints na PR não bastam sozinhos)
- Você já corrigiu a PR à mão nesta área antes (comentários da issue / PRs anteriores)
- O implementador marcou `solo: true`
- Diff grande para o aceite (muitos ficheiros fora da issue)
- Agent declara incerteza no log

## `would_auto: yes` só se

Nenhum item acima, testes do aceite verdes, um assunto, docs actualizados se o contrato mudou, review sem blocker.

Isto **não** autoriza merge. Serve para, após ~20 issues `done`, ver o que de facto precisou de você.
