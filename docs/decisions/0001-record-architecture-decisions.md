# 0001. Registrar decisões de arquitetura

- Status: aceita
- Data: 2026-09-05

## Contexto

O TCC ainda está incompleto e vai mudar. Sem um registro explícito, decisões implícitas no chat ou no código se perdem, e o texto acadêmico diverge da implementação.

## Decisão

Usar Architecture Decision Records em `docs/decisions/` (contexto, decisão, consequências, fontes técnicas). O texto da monografia argumenta o problema; os ADRs amarram o sistema. ADRs não citam a bibliografia da fundamentação teórica.

## Consequências

- Mudanças de rumo ficam rastreáveis.
- Agentes e pessoas novas leem os ADRs antes de inventar outra stack.
- Há custo pequeno de manutenção: cada decisão material precisa de um arquivo.
