# Documentação

Mapa do que ler e quando actualizar. Agentes: [../AGENTS.md](../AGENTS.md). **Como escrever docs:** [guides/documentation.md](./guides/documentation.md).

## Precedência

Em conflito entre ficheiros:

1. **Comportamento visível / URL / HTTP / API / negativos de teste** → [product/behavior.md](./product/behavior.md)
2. **Host, identidade, stack in/out, módulos** → [architecture/](./architecture/)
3. **Estado do checkpoint** → [product/roadmap.md](./product/roadmap.md) (não re-especificar behavior)
4. **Como implementar / testar / chrome** → [reference/](./reference/)
5. **Git, CI, Kamal** → [guides/infra.md](./guides/infra.md) (`AGENTS.md` só resume)
6. **Fila da esteira** → [../.agents/](../.agents/) (não duplicar processo em `docs/`)

## Onde encontrar

| Precisa de | Doc |
| --- | --- |
| O que / como / quando documentar | [guides/documentation.md](./guides/documentation.md) |
| Subir o app (local / produção) | [guides/setup.md](./guides/setup.md) |
| Git, CI, Kamal, commits e PRs | [guides/infra.md](./guides/infra.md) |
| Esteira de agentes (ponte) | [guides/agents.md](./guides/agents.md) · [../.agents/README.md](../.agents/README.md) |
| Critérios / playbooks da esteira | [../.agents/criteria/](../.agents/criteria/) · [../.agents/playbooks/](../.agents/playbooks/) |
| Visão, stack, glossário | [architecture/overview.md](./architecture/overview.md) |
| Hosts, identidades, módulos | [architecture/hosts-and-modules.md](./architecture/hosts-and-modules.md) |
| ADRs (decisões grandes) | [architecture/decisions/](./architecture/decisions/) |
| Diagramas de invariantes | [architecture/diagrams/](./architecture/diagrams/) |
| Checkpoint / o que falta no v1 | [product/roadmap.md](./product/roadmap.md) |
| Comportamento, URLs, API, testes exigidos | [product/behavior.md](./product/behavior.md) |
| Convenções Ruby/Rails | [reference/rails.md](./reference/rails.md) |
| Como escrever testes | [reference/testing.md](./reference/testing.md) |
| Marca, casca e direcção visual | [reference/style.md](./reference/style.md) · [preview.html](./reference/preview.html) |
| Classes daisyUI | [../.agents/references/daisyui/](../.agents/references/daisyui/) |
| Coleção Postman | [../postman/](../postman/) |
| Regras de domínio (agentes) | [../rules/](../rules/) |

## Quando actualizar

Código + testes = comportamento já shipado. Docs = intenção, contratos, restrições e o que ainda falta. Um facto, um arquivo canónico.

Actualize docs **só** se a PR mudar intenção, contrato estável, restrição ou estado do roadmap — não o “como ficou o código”. Detalhe (WHAT / HOW / Verify): [guides/documentation.md](./guides/documentation.md).

| Mudança | Arquivo |
| --- | --- |
| Checkpoint concluído / próximo passo | [product/roadmap.md](./product/roadmap.md) |
| Invariante de host, identidade ou stack | [architecture/](./architecture/) (ADR em `architecture/decisions/` se grande e estável) |
| Comportamento / URL / API do v1 | [product/behavior.md](./product/behavior.md) |
| Convenção de código reutilizável | [reference/rails.md](./reference/rails.md) |
| Convenção de testes | [reference/testing.md](./reference/testing.md) |
| Token, chrome ou marca | [reference/style.md](./reference/style.md) (+ preview se visual) |
| Processo git, CI, Kamal ou setup | [guides/infra.md](./guides/infra.md) / [guides/setup.md](./guides/setup.md) |
| Contrato da esteira de agentes | [guides/agents.md](./guides/agents.md) + [../.agents/](../.agents/) |
| Endpoint `/api` | `behavior.md` + [postman/](../postman/) na mesma fatia |
| Implementação alinhada à spec já escrita | **Nada** em `docs/` |
| Agente errou o mesmo erro duas vezes | Uma linha em `AGENTS.md` ou [../rules/](../rules/) (esteira: `learn:pending` + playbook `belt-learn`) |

Não pertence a `docs/`: changelog de PR, catálogo daisyUI (`.agents/references/daisyui/`), tutoriais genéricos de Rails, o que RuboCop/CI já garantem.
