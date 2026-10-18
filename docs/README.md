# Documentação

Mapa do que ler e quando atualizar. Agentes: [../AGENTS.md](../AGENTS.md).

## Onde encontrar

| Precisa de | Doc |
| --- | --- |
| Subir o app (local / produção) | [guides/setup.md](./guides/setup.md) |
| Git, CI, Kamal, commits e PRs | [guides/infra.md](./guides/infra.md) |
| Esteira de agentes (fila e etapas) | [guides/agents.md](./guides/agents.md) · [../.agents/README.md](../.agents/README.md) |
| Visão, stack, glossário | [architecture/overview.md](./architecture/overview.md) |
| Hosts, identidades, módulos | [architecture/hosts-and-modules.md](./architecture/hosts-and-modules.md) |
| Diagramas de invariantes | [architecture/diagrams/](./architecture/diagrams/) |
| Checkpoint / o que falta no v1 | [product/roadmap.md](./product/roadmap.md) |
| Comportamento, URLs, API, testes exigidos | [product/behavior.md](./product/behavior.md) |
| Convenções Ruby/Rails | [reference/rails.md](./reference/rails.md) |
| Como escrever testes | [reference/testing.md](./reference/testing.md) |
| Marca, casca e direção visual (incl. o que a landing sobe à plataforma) | [reference/style.md](./reference/style.md) · [preview.html](./reference/preview.html) |

## Quando atualizar

Código + testes = comportamento já shipado. Docs = intenção, contratos, restrições e o que ainda falta. Um fato, um arquivo canônico.

Atualize docs **só** se a PR mudar intenção, contrato estável, restrição ou estado do roadmap — não o “como ficou o código”. Se a PR já reescreveu um parágrafo ou tabela, não deixar o identificador antigo nesse ficheiro.

| Mudança | Arquivo |
| --- | --- |
| Checkpoint concluído / próximo passo | [product/roadmap.md](./product/roadmap.md) |
| Invariante de host, identidade ou stack | [architecture/](./architecture/) (ADR em `architecture/decisions/` só se a decisão for grande e estável — criar a pasta no primeiro ADR) |
| Comportamento / URL / API do v1 | [product/behavior.md](./product/behavior.md) |
| Convenção de código reutilizável | [reference/rails.md](./reference/rails.md) |
| Convenção de testes | [reference/testing.md](./reference/testing.md) |
| Token, chrome ou marca | [reference/style.md](./reference/style.md) (+ preview se visual) |
| Processo git, CI, Kamal ou setup | [guides/infra.md](./guides/infra.md) / [guides/setup.md](./guides/setup.md) |
| Contrato da esteira de agentes | [guides/agents.md](./guides/agents.md) (critérios e skills: `.agents/` e `.cursor/skills/belt*`) |
| Implementação alinhada à spec já escrita | **Nada** em `docs/` |
| Agente errou o mesmo erro duas vezes | Uma linha em `AGENTS.md` ou rule/skill (esteira: `learn:pending` + lote `/belt-learn`) |

Não pertence a `docs/`: changelog de PR, catálogo daisyUI (skill), tutoriais genéricos de Rails, o que RuboCop/CI já garantem.
