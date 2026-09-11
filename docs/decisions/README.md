# Decisões de arquitetura

Cada arquivo `NNNN-titulo.md` registra uma decisão durável. Fundamentação acadêmica da monografia não vive neste repositório (rascunho do operador, fora do git).

Formato:

- **Status:** aceita, provisória (padrão até confirmação) ou substituída
- **Contexto:** o problema
- **Decisão:** o que vale
- **Consequências:** o que isso implica
- **Fontes:** apenas referências técnicas (guias Rails, gems, OWASP). Fundamentação acadêmica da monografia não entra nos ADRs.

Regras:

- Uma decisão por arquivo.
- Não apague ADRs; marque como substituída e aponte o sucessor.
- Código não entra aqui, salvo um recorte inevitável (por exemplo um recorte de `database.yml` conceitual).

Índice:

| ADR | Tema |
| --- | --- |
| [0001](./0001-record-architecture-decisions.md) | Como registramos decisões |
| [0002](./0002-stack-and-defaults.md) | Stack Rails e o que não entra agora |
| [0003](./0003-tenancy-and-data-isolation.md) | Multi-tenant: SQLite por organização |
| [0004](./0004-modular-monolith.md) | Monolito modular sem Packwerk/engines no dia 1 |
| [0005](./0005-authentication-and-authorization.md) | Sessão, API e RBAC |
| [0006](./0006-generated-rest-api.md) | API REST gerada |
| [0007](./0007-frontend-hotwire-daisyui.md) | Hotwire, daisyUI, I18n e tokens visuais |
| [0008](./0008-background-jobs.md) | Solid Queue; Redis só se necessário |
| [0009](./0009-testing.md) | Minitest |
| [0010](./0010-cicd-and-deploy.md) | GitHub Actions e Kamal |
| [0011](./0011-tooling-and-sources.md) | Ruby LSP, Herb e fontes de prática |
| [0012](./0012-schema-files-and-evolution.md) | Tipos, arquivos, relações, evolução de schema |
| [0013](./0013-portal-admin-tenant-identity.md) | Portal, admin, tenant e identidades separadas |
| [0014](./0014-generated-api-authentication.md) | API gerada: JWT e HTTP Basic por projeto |
| [0015](./0015-no-outbound-webhooks.md) | Sem webhooks de saída |
| [0016](./0016-development-apex-conectar-localhost.md) | Apex de desenvolvimento: `conectar.localhost` |
