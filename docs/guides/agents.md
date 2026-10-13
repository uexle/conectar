# Esteira de agentes

Fila de trabalho para agentes em paralelo. **A demanda não está no git** — é uma GitHub Issue com label `belt`. Procedimento: [`.agents/README.md`](../../.agents/README.md) e [`.agents/PROCESS.md`](../../.agents/PROCESS.md). Git e PRs de código: [infra.md](./infra.md). Deploy: skill `.cursor/skills/deploy/`.

Vista: [issues `belt` abertas](https://github.com/uexle/projeto-api/issues?q=is%3Aopen+label%3Abelt).

## O que é

Dois Cloud Agents correm `/belt`. A skill **entra em loop sozinha** (não é preciso `/loop`). Cada tick puxa o próximo passo (`review` antes de demanda nova), faz **uma** etapa, actualiza a issue, espera, repete. Spec, aceite e log ficam no corpo/comentários da issue — independentes da branch de produto. Parar: `para` nessa sessão.

Entrada: `/belt-intake` ou o template “Demanda (esteira)”. Merge de PR: sempre você. `would_auto` na issue serve para mais tarde ver o que precisou de intervenção.

## Quando actualizar este guia

Só se mudar o contrato (GitHub como fila, estados, prioridade, regra de merge). Critérios finos: `.agents/criteria/`. Skills: `.cursor/skills/belt*`.
