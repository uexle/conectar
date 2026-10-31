# Regras do repositório

Orientação **agnóstica de ferramenta**. Entrada: [AGENTS.md](AGENTS.md).

## Política

1. **Regras primeiro.** O que deve aplicar-se com fiabilidade (invariantes, domínio, gatilhos) vive em `rules/*.md` ou em `AGENTS.md`.
2. **Playbooks** (procedimentos por etapa) em [`.agents/playbooks/`](.agents/playbooks/) — não em skills de IDE.
3. **Docs de produto** em [`docs/`](docs/) — intenção, contratos, restrições. Como escrever: [`docs/guides/documentation.md`](docs/guides/documentation.md).
4. **Skills de projecto:** só com justificação explícita neste README (progressive disclosure indispensável, formato [Agent Skills](https://agentskills.io) sob `.agents/skills/`, só com os campos do padrão no frontmatter). Activas: `belt`, `belt-local` e `belt-panel`, porque o gatilho `/belt` tem de existir em qualquer ferramenta; só escolhem o playbook e o que é de uma ferramenta fica em `references/{ferramenta}.md`. Catálogo daisyUI = [`.agents/references/daisyui/`](.agents/references/daisyui/).
5. **Adaptadores de ferramenta** só apontam para o canónico, sem copiar procedimento: `.claude/skills/*` (symlinks para `.agents/skills/`, porque o Claude Code não lê essa pasta), `.claude/agents/belt-*.md` (papéis especificador/construtor/revisor com modelo, ferramentas por papel e hooks dos sensores) e `.claude/settings.json` (negações que tornam reais as restrições de git e secrets). Justificação: o Claude Code só despacha subagentes e restringe ferramentas por esses ficheiros; mudou o playbook, o adaptador não muda.

Adaptadores: `CLAUDE.md` e `.github/copilot-instructions.md` são pontes curtas. `.cursor/rules/*.mdc` repetem o corpo de `rules/*.md` (o Cursor injeta o `.mdc`, não segue links) com frontmatter `alwaysApply`/`globs` — ao editar uma regra, actualizar **os dois** ficheiros.

## Inventário

| Ficheiro | Quando carregar |
| --- | --- |
| [core.md](./core.md) | Sempre (com AGENTS.md) |
| [product.md](./product.md) | Produto, hosts, API, roadmap |
| [rails.md](./rails.md) | Ruby/Rails sob `app/`, `test/`, `config/`, … |
| [testing.md](./testing.md) | Ficheiros sob `test/` |
| [style.md](./style.md) | Views, assets, helpers, `public/brand/` |
| [api.md](./api.md) | Controllers `/api`, `routes`, `postman/` |
| [infra.md](./infra.md) | Git, CI, Kamal, deploy, PRs |
| [agents.md](./agents.md) | Esteira (`belt`), intake, review, learn |

## Compactar

Ao acrescentar uma regra: remover ou fundir stale na mesma mudança (add-on-drift + compact-on-add).
