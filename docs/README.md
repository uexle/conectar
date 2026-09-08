# Documentação

Ler por assunto. Não misturar produto com git, nem onboarding com deploy.

| Pasta | Assunto |
| --- | --- |
| [product/](./product/) | O que a plataforma faz |
| [architecture/](./architecture/) | Como as partes se encaixam (hosts, isolamento, API) |
| [decisions/](./decisions/) | Por que (ADRs) |
| [design/foundations.md](./design/foundations.md) | Só marca. Casca: [design/ui.md](./design/ui.md). Manual: [design/preview.html](./design/preview.html) |
| [engineering/](./engineering/) | Como desenvolver: git, máquina, CI, código, roadmap |
| [infrastructure/](./infrastructure/) | Persistência, Kamal, VPS |

Deploy: [`.env.example`](../.env.example) (copiar para `.env`) e [engineering/cicd.md](./engineering/cicd.md). VPS nova: [infrastructure/vps.md](./infrastructure/vps.md).

## Engineering

| Arquivo | Assunto |
| --- | --- |
| [roadmap.md](./engineering/roadmap.md) | Ordem das fatias de produto |
| [git-workflow.md](./engineering/git-workflow.md) | Branches, commits, PRs |
| [development-environment.md](./engineering/development-environment.md) | Máquina nova |
| [coding-guidelines.md](./engineering/coding-guidelines.md) | Estilo de código Rails |
| [cicd.md](./engineering/cicd.md) | GitHub Actions e workflow de deploy |
| [first-tasks.md](./engineering/first-tasks.md) | Fatias depois do esqueleto |

## Infrastructure

| Arquivo | Assunto |
| --- | --- |
| [overview.md](./infrastructure/overview.md) | Componentes de produção |
| [persistence.md](./infrastructure/persistence.md) | SQLite e volume |
| [deploy.md](./infrastructure/deploy.md) | Contrato do Kamal (`deploy.yml`) |
| [vps.md](./infrastructure/vps.md) | VM nova e máquina nova do operador |

Quando uma decisão de produto mudar: ADR + spec funcional, se o comportamento mudar.
