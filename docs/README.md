# Documentação da plataforma

Fonte de verdade para desenvolver: visão, especificação, arquitetura e ADRs. O rascunho acadêmico (`tcc.md`) e o roteiro Oracle/Cloudflare ficam em `local/` na máquina do operador — **não** entram no GitHub.

Decisões de produto já estão nos ADRs. O que falta para produção (VM Ampere, corte DNS do apex) é operacional; ver `local/README.md` quando a capacidade Oracle existir.

## Como ler

1. [product/vision.md](./product/vision.md) — o que a plataforma é e para quem.
2. [product/glossary.md](./product/glossary.md) — vocabulário compartilhado.
3. [product/functional-spec.md](./product/functional-spec.md) — comportamento de alto nível.
4. [architecture/overview.md](./architecture/overview.md) — como as partes se encaixam.
5. [architecture/identity-and-hosts.md](./architecture/identity-and-hosts.md) — três hosts, duas identidades, cadastro.
6. [decisions/](./decisions/) — por que as escolhas técnicas existem.
7. [engineering/roadmap.md](./engineering/roadmap.md) — ordem e priorização (alto nível).
8. [engineering/bootstrap.md](./engineering/bootstrap.md) — o que instalar e o `rails new` (já feito nesta pasta).
9. [engineering/first-tasks.md](./engineering/first-tasks.md) — CI e ordem depois do esqueleto Rails.
10. [engineering/cicd.md](./engineering/cicd.md) — o que o GitHub Actions / Kamal devem fazer (sem IP nem secrets).

Para **subir a app, deps, variáveis e deploy**: [README.md](../README.md) na raiz.

## Mapa das pastas

| Pasta | Conteúdo |
| --- | --- |
| [product/](./product/) | Visão, glossário, especificação funcional, limites de escopo |
| [architecture/](./architecture/) | Hosts e identidade, isolamento, acesso, API, URLs, arquivos/storage |
| [infrastructure/](./infrastructure/) | Persistência, deploy (direção), operação |
| [engineering/](./engineering/) | Bootstrap, ambiente de dev, CI/CD, primeiras tasks |
| [decisions/](./decisions/) | Architecture Decision Records (ADRs) |

## O que esta documentação não é

Não substitui o código. Não congela o texto da monografia. Não descreve classes, gems ou SQL além do necessário para não errar o início.

Quando uma decisão de produto mudar, atualize o ADR correspondente e, se o comportamento mudar, a especificação funcional.
