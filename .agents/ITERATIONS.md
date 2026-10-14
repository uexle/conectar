# Iterações do desenho da esteira

Pedido original (2026-10-13): fila com estado visível; etapas separadas; WIP > novo; merge humano; skills que aprendem; entrada manual.

## v1 (ficheiro no git)

Cards em `.agents/board/`; issue GitHub opcional. Falhou para Cloud Agents em branches divergentes: cada checkout via uma fila diferente. Spec no git misturava demanda com código.

## v2 (issue canónica)

Pedido: spec e qualquer detalhe da demanda **fora** do repositório; dois Cloud Agents em `/belt` (loop **padrão da skill**, sem `/loop` à mão); um claim por etapa; paralelo entre demandas; `next` escolhe a etapa.

- Fonte de verdade: GitHub Issue `belt` (labels + `belt-meta` + comentários)
- `belt.rb` só fala com `gh`
- Claim com `nonce` (dois agentes, mesmo user GitHub)
- Quem desenvolveu não puxa o próprio `review`
- No git permanece só o processo (skills, critérios, script)
- Learn em lote, fora do loop: label `learn:pending` + `/belt-learn` manual (uma PR `documentation` desde a última run)

## v3 (fecho automático)

Pedido: a pessoa só mergeia ou aprova; o bot orquestra o resto.

- `next` prioriza PR `MERGED` (mesmo com a issue já fechada pelo `Closes #n`) e, em `human`, PR com Approve ou `merge:ok`
- Skill `belt-human`: `finalize` → `done`; `merge` → `gh pr merge --merge --auto` para `develop`; `conflicts` → merge de `origin/develop` na branch, fica `human`
- GitHub não deixa o autor aprovar a própria PR → label `merge:ok`
- `would_auto` continua só classificação. Deploy / `main` fora.
- PR de issue: corpo com `Closes #n` (review bloqueia se faltar; `belt-human` acrescenta antes do merge)

## v4 (devolver da revisão humana)

Pedido: a partir de `human`, voltar à esteira com comentários.

- Enquanto `human`, Request changes, label `revise`, ou comentário cuja primeira linha é `revise` → `next` puxa `belt-develop` (`revising`)
- Bounce ganha Approve/`merge:ok` na mesma janela. Comentário sem esse sinal não devolve
- `human_at` no meta: um Request changes anterior a esta passagem por `human` não retriga. `claim --stage revising` tira a label `revise`
- Briefing do develop: comentários humanos (PR/issue), não o parecer do agente

## v5 (fecho visível com a esteira parada)

Pedido: merge no GitHub ou no chat com `/belt` parado deixava `status:review`; o `board` idle escondia o lote.

- `board` lista `por finalizar` e `learn:pending` mesmo sem issue aberta
- `/belt-learn` começa por `finalize` das mergeadas
- `belt-human` no `done` remove `.agents/worktrees/{n}` (e o Puma dessa pasta) **e** apaga a branch da demanda (remota + local); nunca `develop` / `deploy` / `main`
- Bounce humano continua só no GitHub (v4); o chat da implementação não devolve a issue

## v6 (review em três frentes; handoff com prints)

Pedido: a validação de UI falhou sem prints na PR, sem jornada independente, e com chrome vazio / botão falso; o reviewer não corrige — outro agente em `revising`. PR da esteira continua a exigir issue + `Closes #n`; critérios de review **à mão** numa PR sem issue não tocam a fila.

- Review: três frentes (código, testes, jornada); prints = código actual da PR
- Develop: HTML sem prints na PR → não `set-status review`
- Usabilidade: chrome vazio não passa; gancho desabilitado nativo; “atual” segue o persistido
- `/belt` não valida PR sem issue `belt`
