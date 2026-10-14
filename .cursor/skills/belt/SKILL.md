---
name: belt
description: >-
  Picks the next conectar agent-belt GitHub issue, runs exactly one stage,
  then keeps looping on its own until the user says stop. Use when the user
  says esteira, próxima demanda, /belt, work the board, or starts Cloud
  Agents on the belt. Do not wait for the user to type /loop. Do not use
  for deploy, for validating an existing PR that has no belt issue
  (that is belt-review criteria without claiming), or for product
  coding already scoped unless they also want the belt.
icon: git-branch
color: blue
---

# Esteira

Fila = GitHub Issues `belt`. Não leias nem escrevas `.agents/board/`. Processo: [`.agents/PROCESS.md`](../../../.agents/PROCESS.md).

**Um tick = uma etapa.** O loop é o comportamento padrão desta skill: não peças `/loop` à pessoa. Dois Cloud Agents com `/belt` partilham a mesma fila.

## Passos (cada tick)

1. Id desta sessão: se ainda não houver, gera `belt-` + 8 hex e **reutiliza** em todo o tick desta conversa.
2. `ruby .agents/scripts/belt.rb next --agent {id}`
3. `idle` → não inventes produto. Diz o `reason` numa linha. Vai a **Armar o loop**.
4. `ruby .agents/scripts/belt.rb claim {issue} --agent {id} --stage {stage}`
   (`stage:` do `next`; em bounce humano é `revising` mesmo se `status:` ainda for `human`.)
   Lost race / already claimed: não encadeies outra issue neste tick. Vai a **Armar o loop** (intervalo curto).
5. `ruby .agents/scripts/belt.rb show {issue}` — contexto. Não continues a etapa anterior pelo chat.
6. Abre **só** a skill em `skill:` (não `belt-learn` — isso é manual, `/belt-learn`):
   - `belt-specify` → [../belt-specify/SKILL.md](../belt-specify/SKILL.md)
   - `belt-develop` → [../belt-develop/SKILL.md](../belt-develop/SKILL.md)
   - `belt-review` → [../belt-review/SKILL.md](../belt-review/SKILL.md)
   - `belt-human` → [../belt-human/SKILL.md](../belt-human/SKILL.md)
   - `next` com `reason: human requested changes` → [../belt-develop/SKILL.md](../belt-develop/SKILL.md) (`--stage revising`)
7. Handoff: `log`, `release --agent {id}`, `set-status`. Não encadeies a etapa seguinte no mesmo tick.
8. **Armar o loop** (sempre, excepto **Parar**).

Não commites spec. Merge para `develop` **só** com `pr_action` `merge` ou `finalize`. Nunca `main` nem `deploy`.

## Armar o loop

No **fim de cada tick**, deixa um wake. A pessoa não configura intervalo.

Se existir a ferramenta MCP `cursor-subscriptions-subscribe_timer` (Cloud Agent), usa **timer**. Senão (IDE/CLI local), usa **shell monitorizado**. Não uses `sleep` infinito no cloud.

Prompt de cada wake (literal, com o id desta sessão):

```
/belt tick. Agent id: {id}. One stage from ruby .agents/scripts/belt.rb next --agent {id}, then re-arm. Merge to develop only when next prints pr_action merge or finalize. Never merge main or deploy. Stop only if the user said para/stop.
```

Nome estável do timer/sentinel: `loop-belt`.

### Intervalo

| Este tick | Segundos até o próximo |
| --- | --- |
| Etapa concluída (specify / develop / review / human) | 180 |
| Lost race | 60 |
| `idle` | 900 |

Não peças confirmação para continuar. No primeiro tick, uma frase: ficas a puxar sozinho até a pessoa dizer para. A pessoa autoriza o merge (Approve, `merge:ok`, ou merge no GitHub); tu orquestras.

### Timer (cloud)

`subscribe_timer`: `name=loop-belt`, `prompt` acima, `delaySeconds` da tabela.

Rearmar com o mesmo `name` **não** actualiza o intervalo. Se o delay mudou: `list_subscriptions`, `unsubscribe` o `loop-belt`, voltar a `subscribe_timer`. Se o delay é o mesmo, não toques no timer.

O primeiro trabalho deste `/belt` já correu; o primeiro fire do servidor é o tick seguinte.

### Shell (local)

No fim do turno, one-shot (não `while true` se fores mudar o intervalo):

```bash
sleep {segundos}
echo 'AGENT_LOOP_WAKE_belt {"prompt":"/belt tick. Agent id: {id}. One stage from ruby .agents/scripts/belt.rb next --agent {id}, then re-arm. Merge to develop only when next prints pr_action merge or finalize. Never merge main or deploy. Stop only if the user said para/stop."}'
```

`notify_on_output` com padrão `^AGENT_LOOP_WAKE_belt`. Título: `Loop belt: next issue`. Não dupliques se o sleeper ainda estiver vivo. No wake: lê o `prompt`, executa um tick, rearma.

## Parar

A pessoa diz `para`, `stop`, `pausa a esteira`, `chega`. Então: não rearma. Cloud: `unsubscribe` `loop-belt`. Local: mata o PID do sleeper. Confirma que parou. Não merges nem inventes um último card.
