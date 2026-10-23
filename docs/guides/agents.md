# Esteira de agentes

Fila = GitHub Issues com label `belt`. **Processo e comandos:** [`.agents/README.md`](../../.agents/README.md) e [`.agents/PROCESS.md`](../../.agents/PROCESS.md). Critérios: [`.agents/criteria/`](../../.agents/criteria/). Playbooks: [`.agents/playbooks/`](../../.agents/playbooks/) (entrada: [`belt-lead.md`](../../.agents/playbooks/belt-lead.md)).

Git e PRs de código: [infra.md](./infra.md). Deploy: [`.agents/playbooks/deploy.md`](../../.agents/playbooks/deploy.md). Documentação: [documentation.md](./documentation.md).

Vista: [issues `belt` abertas](https://github.com/uexle/projeto-api/issues?q=is%3Aopen+label%3Abelt).

Contrato (v7): o dono fala com um **líder** que despacha trabalhadores por etapa e por faixa (`dominio`, `interface`, `plataforma`); o revisor é sempre outro contexto e o `belt.rb` barra `human` sem revisão independente; o merge para `develop` só acontece com autorização do dono (chat, `merge:ok`, Approve ou merge dele).

## Quando actualizar este guia

Só se mudar o **contrato** (GitHub como fila, papéis, estados, faixas, regra de merge, como o learn entra). Critérios finos e passos: `.agents/criteria/` e `.agents/playbooks/`.
