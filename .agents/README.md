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
```

| Quem | O quê |
| --- | --- |
| Você | `/belt-intake` ou issue “Demanda (esteira)”. Merge de PRs. `/belt-learn` quando quiseres o lote de docs. |
| Agente | `/belt` — puxa o próximo passo e **continua em loop** até `para`. Não puxa learn. |
| Manual | `/belt-specify` `/belt-develop` `/belt-review` numa issue; `/belt-learn` no lote `learn:pending`. |

Uma invocação = **uma etapa** de **uma** issue. A mesma issue não tem dois claims ao mesmo tempo. Dois agentes: ou a mesma demanda em sequência (specify depois develop), ou duas demandas em paralelo.

## Prioridade

1. `review` (quem **não** desenvolveu aquela issue)
2. `revising`
3. `developing` com claim stale (> 4 h)
4. `ready`
5. `inbox` / `specifying`
6. `human` / `blocked` — só se você pedir

Nunca puxar `inbox`/`ready` se existir `review` ou `revising` livre. Teto: 2 `developing` com claim fresco.

## O que está no git vs no GitHub

| No git (processo) | No GitHub (demanda) |
| --- | --- |
| Skills, critérios, `belt.rb`, este README | Spec, aceite, status, claim, log, `would_auto` |
| Código e PRs de produto | Issue `belt` + labels `status:*` / `priority:*` / `learn:pending` |

Merge de PR de produto: **sempre humano**. Deploy: skill `deploy`, fora da esteira.
