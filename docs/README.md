# Documentação

Ler por assunto. Não misturar produto com git, nem onboarding com deploy.

| Pasta | Assunto |
| --- | --- |
| [product/](./product/) | O que a plataforma faz |
| [architecture/](./architecture/) | Como as partes se encaixam (hosts, isolamento, API) |
| [decisions/](./decisions/) | Por que (ADRs) |
| [engineering/](./engineering/) | Como desenvolver: git, máquina, CI, código, roadmap |
| [infrastructure/](./infrastructure/) | Persistência, Kamal, VPS |

Rascunho acadêmico e IDs desta conta Oracle/Cloudflare: pasta `local/` na máquina do operador (fora do git).

## Engineering

| Arquivo | Assunto |
| --- | --- |
| [roadmap.md](./engineering/roadmap.md) | Ordem das fatias de produto |
| [git-workflow.md](./engineering/git-workflow.md) | Branches, commits, PRs |
| [development-environment.md](./engineering/development-environment.md) | Máquina nova |
| [coding-guidelines.md](./engineering/coding-guidelines.md) | Estilo de código Rails |
| [cicd.md](./engineering/cicd.md) | GitHub Actions e workflow de deploy |
| [first-tasks.md](./engineering/first-tasks.md) | Fatias depois do esqueleto |
| [bootstrap.md](./engineering/bootstrap.md) | Só se for **regerar** o `rails new` |

## Infrastructure

| Arquivo | Assunto |
| --- | --- |
| [overview.md](./infrastructure/overview.md) | Componentes de produção |
| [persistence.md](./infrastructure/persistence.md) | SQLite e volume |
| [deploy.md](./infrastructure/deploy.md) | Contrato do Kamal (`deploy.yml`) |
| [vps.md](./infrastructure/vps.md) | Primeiro servidor e VPS nova |

Quando uma decisão de produto mudar: ADR + spec funcional, se o comportamento mudar.
