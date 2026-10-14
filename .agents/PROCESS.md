# Processo da esteira

A fila **não** está no repositório. Issue GitHub com label `belt` = demanda. Skills e critérios neste diretório ensinam o agente; não guardam o trabalho.

## 1. Pedido

Dois (ou mais) agentes — de preferência Cloud — arrancam com `/belt` e **continuam em loop sozinhos**. Cada tick puxa **uma** etapa, move o estado, espera, repete. A issue é o contexto do tick (não a etapa anterior do chat).

Qualquer um dos agentes faz qualquer etapa, conforme o `next`. A mesma demanda: um agente de cada vez (claim). Demandas diferentes: em paralelo. Quem implementou não puxa o `review` da mesma issue (excepto `solo: true`).

Merge de produto: tu autorizas (Approve, `merge:ok`, ou merge teu); o bot orquestra para `develop` e fecha a issue. Aprendizado: lote **manual** `/belt-learn` (label `learn:pending` → uma PR `documentation`). Não entra no loop.

## 2. Fonte de verdade

| Dado | Onde |
| --- | --- |
| Fila, status, prioridade | labels `status:*`, `priority:*` + bloco `<!-- belt-meta` no corpo |
| Aprendizado pendente | label `learn:pending` (aberta ou fechada; lote `/belt-learn`) |
| Autorização de merge | label `merge:ok` na issue/PR, Approve, ou a PR já `MERGED` |
| Spec, aceite, fora de escopo, plano de teste | corpo da issue |
| Quem está na etapa (claim) | `belt-meta.claim` (`by`, `stage`, `at`, `nonce`) |
| Log das etapas | comentários da issue (`belt.rb log`) |
| Código | git / PR para `develop` (não leva spec) |
| Como trabalhar | `.agents/` e `.cursor/skills/belt*` |

`ruby .agents/scripts/belt.rb next --agent {id}` lê **só** o GitHub. A branch de produto é irrelevante para a fila.

Dois agentes no mesmo utilizador GitHub: o assignee da issue **não** distingue sessões. O claim com `nonce` (compare-and-swap no corpo) distingue. Perdeste a corrida → puxa o próximo.

## 3. Issue

Template de entrada: [`.github/ISSUE_TEMPLATE/belt.yml`](../.github/ISSUE_TEMPLATE/belt.yml). Criação por agente: `belt.rb create`.

O corpo tem de bastar a um agente frio: intenção, links para `docs/`, aceite testável, fora de escopo, plano de teste, UI/API. Não copiar `behavior.md` — link + delta.

Identificador = número da issue (`#42`). Branch de produto sugerida: `feat/42-…` / `fix/42-…`.

## 4. Estados

```
inbox ──► specifying ──► ready ──► developing ──► review ──► human ──► done (fecha a issue)
              │                      ▲    │          │
              │                      │    │          ▼
              │                      └── revising ◄──┘
              ▼
           blocked
```

| Status | Skill |
| --- | --- |
| `inbox` / `specifying` | `belt-specify` |
| `ready` / `developing` / `revising` | `belt-develop` |
| `review` | `belt-review` |
| `human` (PR mergeada / autorizada) | `belt-human` |
| `blocked` | — (você) |
| `done` | — (fecha a issue; learn é outro gatilho) |

## 5. Prioridade

1. PR mergeada por finalizar (`done`) ou `human` com PR autorizada (`merge` / conflitos)
2. `review` sem claim, e `developed_by` ≠ este `--agent` (salvo `solo`)
3. `revising` sem claim
4. `developing` stale (> 4 h)
5. `ready`
6. `specifying` stale, depois `inbox`

`human` sem autorização e `blocked` fora do `next`. WIP de revisão bloqueia puxar novo. Máximo 2 `developing` com claim fresco.

## 6. Paralelismo

- Um tick `/belt` = uma etapa. A skill rearma o wake; **não** encadear specify→develop no mesmo tick.
- Dois Cloud Agents: o A pode specify `#12` enquanto o B develop `#13`; ou o A termina specify `#12`, liberta, o B puxa develop `#12`.
- Código em paralelo: `git worktree add .agents/worktrees/{n} -b tipo/{n}-… origin/develop` se o working tree estiver sujo ou já houver outro develop.
- Subagentes Task só *dentro* da etapa. Não substituem `/belt-review`.

## 7. Handoff (sempre no GitHub)

1. Comentário: `ruby .agents/scripts/belt.rb log {n} "…"` (o que mudou, PR, testes)
2. `release {n} --agent {id}`
3. `set-status {n} {status}`
4. Se develop: `set {n} --pr URL --branch NAME --developed-by {id}`

Nada disto é commit. Não criar ficheiros em `.agents/board/`. Não abrir PR só de board.

## 8. Etapas

**Intake** — você ou `/belt-intake`. `create` → `inbox`. Não especifica a fundo se ainda for um parágrafo.

**Specify** — critérios [criteria/specify.md](./criteria/specify.md). `edit-body` com aceite. Sem código de produto. → `ready` ou `blocked`.

**Develop** — [criteria/develop.md](./criteria/develop.md). Branch a partir de `origin/develop`. PR para `develop`, corpo com **`Closes #n`** (keyword GitHub; só `#n` não fecha). Causa raiz + correlatos da mesma regra. UI: prints da jornada na PR. Self-check. Não revisa. → `review`.

**Review** — [criteria/review.md](./criteria/review.md). Recusa se `developed_by` for este agente (salvo `solo`). Testes + jornada se UI; prints na PR. Não corrige comportamento. → `human` ou `revising`. Preenche `would_auto`.

**Human** — [criteria/human.md](./criteria/human.md). Tu autorizas. `next` puxa quando a PR está `MERGED` ou (status `human` + Approve/`merge:ok`). O bot mergeia para `develop` (`--auto` se o CI ainda corre), resolve conflitos com `origin/develop`, e `set-status done`. `Closes #n` no GitHub **não** chega: falta a label `status:done`.

**Learn** — [criteria/learn.md](./criteria/learn.md). **Manual:** `/belt-learn`. Lê todas as `learn:pending` desde a última run, uma PR `documentation` com os guardrails, `clear-learn` no lote. Não entra no `/belt`. Merge da PR: você. Eventualmente rotina.

## 9. `would_auto`

`human_merge` é sempre required. A review classifica `would_auto` no meta. `would_auto: yes` **não** dispara merge. Críticos em [criteria/human.md](./criteria/human.md) não se relaxam sem decisão tua sobre essa lista.

## 10. Loop

Padrão da skill `/belt`: depois de cada tick, arma o próximo wake (timer Cloud ou shell local). A pessoa não configura intervalo.

| Este tick | Espera |
| --- | --- |
| Etapa concluída | 3 min |
| Lost race | 1 min |
| `idle` | 15 min |

Tick `idle` → não inventar trabalho. Parar só com `para` / `stop` / `pausa a esteira`.

Id de sessão: no primeiro `/belt` desta conversa, gera um id curto (`belt-` + 8 hex) e **reutiliza-o** em todos os `next`/`claim`/`release` e no prompt do wake. Dois agentes = duas conversas = dois ids.

## 11. O que a esteira não faz

- Guardar spec, status ou log no git
- Merge para `develop` sem Approve, `merge:ok`, ou a PR já mergeada por ti (deploy continua a skill `deploy`; nunca `main`)
- Inventar stack / host / Node / SPA
- Tratar `.planning/` como fila
- Documentar aprendizado no `done` de cada issue (isso é `/belt-learn`)
