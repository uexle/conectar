# Esteira de agentes

Fila de trabalho para agentes em paralelo. **A demanda não está no git** — é uma GitHub Issue com label `belt`. Procedimento: [`.agents/README.md`](../../.agents/README.md) e [`.agents/PROCESS.md`](../../.agents/PROCESS.md). Git e PRs de código: [infra.md](./infra.md). Deploy: skill `.cursor/skills/deploy/`.

Vista: [issues `belt` abertas](https://github.com/uexle/projeto-api/issues?q=is%3Aopen+label%3Abelt).

## O que é

Dois Cloud Agents correm `/belt`. A skill **entra em loop sozinha** (não é preciso `/loop`). Cada tick puxa o próximo passo (PR mergeada/autorizada, depois `review`, depois demanda nova), faz **uma** etapa, actualiza a issue, espera, repete. Spec, aceite e log ficam no corpo/comentários da issue — independentes da branch de produto. Parar: `para` nessa sessão.

Entrada: `/belt-intake` ou o template “Demanda (esteira)”. Toda PR da esteira vem de uma issue aberta; o corpo leva **`Closes #n`** (senão a issue não fecha no merge). Critérios de review **à mão** numa PR sem issue `belt` não fazem claim nem mexem na fila. Depois da review, autorizas o merge (Approve, label `merge:ok`, ou merge teu no GitHub) **ou** devolves à esteira (Request changes na PR, label `revise`, ou comentário que começa por `revise` — os outros comentários são o briefing). O bot mergeia para `develop`, resolve conflitos com `origin/develop`, põe `status:done`, e no fecho apaga a worktree e a branch da demanda. Com a esteira parada, o merge no GitHub fecha a issue; o `board` lista **por finalizar** e `learn:pending` mesmo sem issue aberta até `/belt` ou `/belt-learn` fazer `finalize`. `would_auto` na issue **não** dispara merge — serve para mais tarde ver o que precisou de intervenção. `Closes #n` fecha a issue no GitHub mas **não** põe `status:done`.

Aprendizado **não** é etapa do loop. Issue com guardrail real leva `learn:pending`. Quando quiseres (hoje à mão; depois rotina), `/belt-learn` lê o lote desde a última run e abre **uma** PR `documentation`. Vista: [issues `learn:pending`](https://github.com/uexle/projeto-api/issues?q=label%3Abelt+label%3Alearn%3Apending).

## Quando actualizar este guia

Só se mudar o contrato (GitHub como fila, estados, prioridade, regra de merge, como o learn entra). Critérios finos: `.agents/criteria/`. Skills: `.cursor/skills/belt*`.
