# Esteira de agentes

A **demanda** (spec, estado, claim, log) vive no GitHub, não no git. Dois Cloud Agents no mesmo loop vêem a mesma fila, em qualquer branch.

Processo: [PROCESS.md](./PROCESS.md). Critérios: [criteria/](./criteria/). Vista: [issues com label `belt`](https://github.com/uexle/projeto-api/issues?q=is%3Aopen+label%3Abelt).

## Arranque (dois agentes)

Em **duas** sessões Cloud Agent:

```
/belt
```

A skill **fica em loop sozinha** (não é preciso `/loop`). Cada tick: `next` → uma etapa → espera → repete. O outro agente puxa o que ficou na fila. Parar: `para` / `stop` nessa sessão.

## Comandos

```bash
ruby .agents/scripts/belt.rb next --agent {id-desta-sessão}
ruby .agents/scripts/belt.rb board
ruby .agents/scripts/belt.rb show 42
ruby .agents/scripts/belt.rb learn-queue
ruby .agents/scripts/belt.rb pr-state 42
```

| Quem | O quê |
| --- | --- |
| Você | `/belt-intake` ou issue “Demanda (esteira)”. Autorizas o merge (Approve, `merge:ok`, ou merge teu) **ou** devolves (Request changes, label `revise`, comentário `revise`). `/belt-learn` quando quiseres o lote de docs. |
| Agente | `/belt` — puxa o próximo passo e **continua em loop** até `para`. Mergeia para `develop` quando autorizares. Não puxa learn. |
| Manual | `/belt-specify` `/belt-develop` `/belt-review` `/belt-human` numa issue; `/belt-learn` no lote `learn:pending`. `/belt-review` numa PR **sem** issue `belt`: só os critérios, sem claim. |

Uma invocação = **uma etapa** de **uma** issue. A mesma issue não tem dois claims ao mesmo tempo. Dois agentes: ou a mesma demanda em sequência (specify depois develop), ou duas demandas em paralelo.

## Prioridade

1. PR mergeada por finalizar, ou `human` com Approve / `merge:ok` (merge ou conflitos)
2. `review` (quem **não** desenvolveu aquela issue)
3. `human` com bounce (Request changes / `revise` / comentário `revise`)
4. `revising`
5. `developing` com claim stale (> 4 h)
6. `ready`
7. `inbox` / `specifying`
8. `human` sem autorização nem bounce / `blocked` — não entram no `next`

Nunca puxar `inbox`/`ready` se existir `review` ou `revising` livre. Teto: 2 `developing` com claim fresco.

## O que está no git vs no GitHub

| No git (processo) | No GitHub (demanda) |
| --- | --- |
| Skills, critérios, `belt.rb`, este README | Spec, aceite, status, claim, log, `would_auto` |
| Código e PRs de produto | Issue `belt` + labels `status:*` / `priority:*` / `learn:pending` / `merge:ok` / `revise` |

Merge para `develop`: tu autorizas; o bot executa e põe `status:done`. No fecho definitivo apaga a worktree `{n}` e a branch da demanda (nunca `develop` / `deploy` / `main`). Com `/belt` parado, o merge no GitHub fecha a issue e o `board` ainda mostra **por finalizar** até o próximo `/belt` ou `/belt-learn`. Deploy: skill `deploy`, fora da esteira. Nunca `main`.
