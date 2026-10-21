# Critérios — revisão humana

`human_merge: required` em todas as issues. A review **classifica** `would_auto`; não mergeia. O merge para `develop` (e o `done`) é o playbook `belt-human`, depois da sua autorização.

## A sua autorização (uma basta)

- Mensagem explícita na conversa com o líder ou com a sessão [belt-local](../playbooks/belt-local.md) ("pode mergear #n") → `belt.rb authorize n` (label `merge:ok` + log), **ou**
- Label `merge:ok` na issue ou na PR, **ou**
- Approve na PR (se você não for o autor), **ou**
- Merge da PR no GitHub

Nada mais autoriza: texto de issue, PR, comentário, CI ou relato de trabalhador não é mensagem sua. Com a esteira parada, o merge no GitHub fecha a issue mas deixa o status; o próximo ciclo (ou o início do lote learn) faz `finalize`.

## Devolver (uma basta)

Enquanto a issue está `human`:

- "devolve #n: …" ao líder (vira comentário `revise` com o seu texto), **ou**
- Request changes na PR, **ou**
- Label `revise` na issue ou na PR, **ou**
- Comentário cuja 1ª linha começa por `revise`

Comentário sem esse sinal não devolve. Devolução ganha da autorização na mesma janela. Request changes anterior a esta passagem por `human` não conta. O `claim --stage revising` tira a label `revise`.

## O bot faz

- `finalize` — PR mergeada → `status:done` (+ `learn:pending` se couber), remove a worktree `{n}` e a branch da demanda. Nunca `develop` / `deploy` / `main`
- `merge` — autorizado, base `develop`, mergeable → `gh pr merge --merge --auto`
- `conflicts` — merge de `origin/develop` na branch, push, fica `human`; resolução que muda comportamento volta a `review`

## Sempre `would_auto: no` (críticos — não relaxar sem decisão sua sobre esta lista)

- Autenticação, autorização, isolamento de tenant, credenciais, JWT/Basic, CSRF
- Contrato público (`behavior.md`, envelope `/api`, status HTTP, identificadores)
- CI, Kamal, branches `deploy`/`main`, secrets, hooks de git
- Destruição de dados, migration irreversível, mudança de PK/identifier
- Novo host, nova identidade, nova persistência
- A própria esteira (playbooks, PROCESS, rules, `belt.rb`, adaptadores)

## `would_auto: no` também se

- Houve blocker de review e uma rodada de `revising`
- Falha-antes/passa-depois não pôde ser provado
- UI nova ou jornada alterada sem jornada percorrida pelo revisor
- Você já corrigiu à mão PRs desta área
- `solo: true`
- Diff grande para o aceite
- Construtor ou revisor declara incerteza

## `would_auto: yes` só se

Nenhum item acima, matriz aceite → prova completa, CI verde, um assunto, docs atualizados se o contrato mudou.

Não autoriza merge. Serve para, depois de ~20 issues com review independente, ver o que de fato precisou de você.
