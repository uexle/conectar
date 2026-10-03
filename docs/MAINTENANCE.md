# Manutenção da documentação

Política para humanos e agentes. Sem isto, a árvore de `docs/` volta a crescer a cada PR.

## Fonte da verdade

| Tipo de fato | Fonte |
| --- | --- |
| Comportamento já implementado | Código + testes |
| O que ainda deve ser construído | [product/roadmap.md](./product/roadmap.md) e [product/behavior.md](./product/behavior.md) |
| Invariantes de arquitetura (hosts, identidade, módulos, stack) | [architecture/](./architecture/) |
| Como escrever código neste repo | [reference/rails.md](./reference/rails.md) + RuboCop omakase |
| Identidade visual | [reference/style.md](./reference/style.md) + [preview.html](./reference/preview.html) |
| Git, CI, deploy, setup | [guides/](./guides/) |
| Como o agente deve se comportar | [AGENTS.md](../AGENTS.md) + [`.cursor/rules/`](../.cursor/rules/) |

Se código e doc divergirem: corrigir o bug **ou** atualizar a doc — não deixar os dois.

## Quando atualizar docs nesta PR

Atualize docs **só** se a mudança alterar intenção, contrato estável, restrição ou estado do roadmap. Não espelhe “como ficou o código” em prosa.

| Mudança | Arquivo |
| --- | --- |
| Checkpoint concluído / próximo passo | [product/roadmap.md](./product/roadmap.md) |
| Novo invariante de host, identidade ou stack | [architecture/](./architecture/) (+ ADR curto se a decisão for grande) |
| Novo comportamento ou contrato de URL/API ainda no v1 | [product/behavior.md](./product/behavior.md) |
| Nova convenção de código reutilizável | [reference/rails.md](./reference/rails.md) |
| Token, chrome ou marca | [reference/style.md](./reference/style.md) (+ preview se visual) |
| Processo de git, CI, Kamal ou setup | [guides/infra.md](./guides/infra.md) / [guides/setup.md](./guides/setup.md) |
| Implementação alinhada à spec já escrita | **Nada** em `docs/` |
| Agente errou o mesmo erro duas vezes | Uma linha em `AGENTS.md`, rule ou skill — não um ensaio |

## O que não pertence a docs

- Changelog de PRs (fica no git / corpo da PR).
- Catálogos longos de componentes (skill, ex. daisyUI).
- Tutoriais genéricos de Rails (apontar para [Rails Guides](https://guides.rubyonrails.org/)).
- Duplicata do que o RuboCop ou o CI já garantem.

## ADRs

Decisões arquiteturais novas e estáveis: `docs/architecture/decisions/NNNN-titulo-curto.md` (número sequencial). Uma decisão por arquivo. Linkar a partir de [overview.md](./architecture/overview.md) quando mudar stack ou invariante. Não usar ADR para feature de checkpoint — isso é roadmap/behavior.
