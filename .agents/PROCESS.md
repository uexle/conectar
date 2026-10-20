# Processo da esteira

A fila **não** está no repositório. Issue GitHub com label `belt` = demanda. Playbooks e critérios neste diretório ensinam o agente; não guardam o trabalho.

## 1. Pedido

Dois (ou mais) agentes — de preferência Cloud — arrancam com `/belt` e **continuam em loop sozinhos**. Cada tick puxa **uma** etapa, move o estado, espera, repete. A issue é o contexto do tick (não a etapa anterior do chat).

Qualquer um dos agentes faz qualquer etapa, conforme o `next`. A mesma demanda: um agente de cada vez (claim). Demandas diferentes: em paralelo. Quem implementou não puxa o `review` da mesma issue (excepto `solo: true`).

Merge de produto: tu autorizas (Approve, `merge:ok`, ou merge teu); o bot orquestra para `develop` e fecha a issue. Devolver em `human`: Request changes, label `revise`, ou comentário `revise`. Aprendizado: lote **manual** `/belt-learn` (label `learn:pending` → uma PR `documentation`). Não entra no loop.

## 2. Fonte de verdade

| Dado | Onde |
| --- | --- |
| Fila, status, prioridade | labels `status:*`, `priority:*` + bloco `<!-- belt-meta` no corpo |
| Aprendizado pendente | label `learn:pending` (aberta ou fechada; lote `/belt-learn`) |
| Autorização de merge | label `merge:ok` na issue/PR, Approve, ou a PR já `MERGED` |
| Devolver da revisão humana | Request changes na PR, label `revise` na issue/PR, ou comentário que começa por `revise` |
| Spec, aceite, fora de escopo, plano de teste | corpo da issue |
| Quem está na etapa (claim) | `belt-meta.claim` (`by`, `stage`, `at`, `nonce`) |
| Log das etapas | comentários da issue (`belt.rb log`) |
| Código | git / PR para `develop` (não leva spec) |
| Como trabalhar | `.agents/` (PROCESS, criteria, [playbooks/](./playbooks/)) · [rules/agents.md](../rules/agents.md) |

`ruby .agents/scripts/belt.rb next --agent {id}` lê **só** o GitHub. A branch de produto é irrelevante para a fila.

Dois agentes no mesmo utilizador GitHub: o assignee da issue **não** distingue sessões. O claim com `nonce` (compare-and-swap no corpo) distingue. Perdeste a corrida → puxa o próximo.

## 3. Issue

Template de entrada: [`.github/ISSUE_TEMPLATE/belt.yml`](../.github/ISSUE_TEMPLATE/belt.yml). Criação por agente: `belt.rb create`.

O corpo tem de bastar a um agente frio: intenção, links para `docs/`, aceite testável, fora de escopo, plano de teste, UI/API. Não copiar `behavior.md` — link + delta.

Identificador = número da issue (`#42`). Branch de produto sugerida: `feat/42-…` / `fix/42-…`.

## 4. Estados

```
inbox ──► specifying ──► ready ──► developing ──► review ──► human ──► done (fecha a issue)
              │                      ▲    │          │         │
              │                      │    │          ▼         │
              │                      └── revising ◄──┴─────────┘
              ▼
           blocked
```

| Status | Playbook |
| --- | --- |
| `inbox` / `specifying` | [playbooks/belt-specify.md](./playbooks/belt-specify.md) |
| `ready` / `developing` / `revising` | [playbooks/belt-develop.md](./playbooks/belt-develop.md) |
| `review` | [playbooks/belt-review.md](./playbooks/belt-review.md) |
| `human` (PR mergeada / autorizada) | [playbooks/belt-human.md](./playbooks/belt-human.md) |
| `blocked` | — (você; com `blocked_by`, sai sozinha quando as dependências fecham) |
| `done` | — (fecha a issue; learn é outro gatilho) |

### Dependências e programas

Uma fatia que precisa de outra nasce `blocked` com `blocked_by` (números) e `resume_status` (`inbox` por omissão): `belt.rb create --blocked-by 12,13` ou `set N --blocked-by 12,13`. O `next` devolve a issue a `resume_status` (comentário no log) quando **todas** as dependências fecharam como *concluídas* (merge com `Closes #n` ou `done`). Fechada como *not planned*, inexistente ou ilegível **não** desbloqueia. `blocked` sem `blocked_by` é decisão humana e nunca é tocado. A ordem entre fatias vem das dependências, não da prioridade nem da data.

**Programa** (âncora): issue que só descreve o conjunto e aponta as filhas. Fica `blocked` (sem `blocked_by`) para o `next` não a especificar de novo. Cada filha traz `Programa: #n` no corpo. **Quem fecha a última filha fecha a âncora** (passo do `finalize` em [belt-human](./playbooks/belt-human.md)); sem esse gatilho a âncora fica aberta para sempre.

## 5. Prioridade

1. PR mergeada por finalizar (`done`) ou `human` com PR autorizada (`merge` / conflitos)
2. `review` sem claim, e `developed_by` ≠ este `--agent` (salvo `solo`)
3. `human` com bounce (Request changes / `revise` / comentário `revise`) — playbook `belt-develop`
4. `revising` sem claim
5. `developing` stale (> 4 h)
6. `ready`
7. `specifying` stale, depois `inbox`

`human` sem autorização nem bounce, e `blocked`, fora do `next`. Bounce ganha a `merge:ok`/Approve na mesma janela. WIP de revisão bloqueia puxar novo. Máximo 2 `developing` com claim fresco.

## 6. Paralelismo

- Um tick `/belt` = uma etapa. O playbook rearma o wake; **não** encadear specify→develop no mesmo tick.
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

**Develop** — [criteria/develop.md](./criteria/develop.md). Branch a partir de `origin/develop`, ou a branch/PR já no meta se for `revising`. PR para `develop`, corpo com **`Closes #n`** (keyword GitHub; só `#n` não fecha). Causa raiz + correlatos da mesma regra. UI: prints da jornada na PR — sem eles não há handoff a `review`. Self-check (`test:system` também em PR só de docs). Não revisa. → `review`.

**Review** — [criteria/review.md](./criteria/review.md). Recusa se `developed_by` for este agente (salvo `solo`). Três frentes (código, testes, jornada se UI); prints na PR do código actual. CI `test:system` vermelho bloqueia o merge (também docs; também se o caso não toca o diff). Não corrige — blocker → outro agente em `revising`. → `human` ou `revising`. Preenche `would_auto`.

**Human** — [criteria/human.md](./criteria/human.md). Tu autorizas **ou** devolves. `next` puxa merge quando a PR está `MERGED` ou (status `human` + Approve/`merge:ok` sem bounce). Devolver: Request changes, label `revise`, ou comentário que começa por `revise` → `revising` (`belt-develop`); os outros comentários da PR/issue são o briefing. O bot mergeia para `develop` (`--auto` se o CI ainda corre), resolve conflitos com `origin/develop`, e `set-status done`. `Closes #n` no GitHub **não** chega: falta a label `status:done`. Merge com a esteira parada: o próximo `/belt` ou o início de `/belt-learn` ainda faz `finalize`. `board` mostra fechadas por finalizar e `learn:pending` mesmo sem issue aberta. No `done`, **sempre** apaga a worktree `.agents/worktrees/{n}` (e o processo dessa pasta) **e** a branch da demanda (remota + local). Nunca `develop` / `deploy` / `main`. Não o `bin/dev` da raiz.

**Learn** — [criteria/learn.md](./criteria/learn.md). **Manual:** `/belt-learn`. Primeiro `finalize` das mergeadas ainda sem `status:done`; depois o lote `learn:pending`, uma PR `documentation`, `clear-learn`. Não entra no `/belt`. Merge da PR: você. Eventualmente rotina.

## 9. `would_auto`

`human_merge` é sempre required. A review classifica `would_auto` no meta. `would_auto: yes` **não** dispara merge. Críticos em [criteria/human.md](./criteria/human.md) não se relaxam sem decisão tua sobre essa lista.

## 10. Loop

Padrão do playbook `/belt`: depois de cada tick, arma o próximo wake (timer Cloud ou shell local). A pessoa não configura intervalo.

| Este tick | Espera |
| --- | --- |
| Etapa concluída | 3 min |
| Lost race | 1 min |
| `idle` | 15 min |

Tick `idle` → não inventar trabalho. Parar só com `para` / `stop` / `pausa a esteira`.

Id de sessão: no primeiro `/belt` desta conversa, gera um id curto (`belt-` + 8 hex) e **reutiliza-o** em todos os `next`/`claim`/`release` e no prompt do wake. Dois agentes = duas conversas = dois ids.

## 11. O que a esteira não faz

- Guardar spec, status ou log no git
- Merge para `develop` sem Approve, `merge:ok`, ou a PR já mergeada por ti (deploy continua o playbook `deploy`; nunca `main`)
- Tratar um comentário qualquer em `human` (ou o chat da implementação) como bounce — só Request changes, label `revise`, ou primeira linha `revise`
- Inventar stack / host / Node / SPA
- Tratar `.planning/` como fila
- Documentar aprendizado no `done` de cada issue (isso é `/belt-learn`)
- Validar uma PR sem issue `belt` puxando `/belt` (não há cartão). Aí: critérios de `belt-review` **sem** claim, log nem status. PR da esteira vem sempre de uma issue aberta.
