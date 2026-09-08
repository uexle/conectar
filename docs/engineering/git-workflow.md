# Git: branches, commits e PRs

Desenvolvimento **sempre** entra em `develop` primeiro. No GitHub a branch padrão é `develop`.

## Branches

| Branch | Papel |
| --- | --- |
| `develop` | Integração. Toda PR de trabalho aponta para cá. |
| `deploy` | Staging do release. Merge de `develop` quando for organizar o que vai a produção. |
| `main` | Produção. Só recebe merge de `deploy` **via PR**. Push em `main` dispara o deploy (quando o CD estiver ligado). |

**Proibido:** `git push` para `main` (direto ou `--force`). O GitHub rejeita. Merge só pela PR `deploy` → `main`.

Hook local opcional: `.githooks/pre-push` (`git config core.hooksPath .githooks`).

Não commitar direto em `main` nem em `deploy`.

## Fluxo

1. Branch a partir de `develop` (`feat/…`, `fix/…`, `chore/…`).
2. PR **para `develop`**. Título em inglês, verbo no início (`Add`, `Fix`, `Update`, `Remove`).
3. CI verde → merge.
4. Release: PR `develop` → `deploy`.
5. Produção: PR `deploy` → `main`.

Dependabot: `chore(deps):`; o título da PR pode ficar no formato do Dependabot.

## Commits

[Conventional Commits](https://www.conventionalcommits.org/), inglês, imperativo, sem ponto final.

Tipos: `feat`, `fix`, `chore`, `docs`, `ci`, `test`, `refactor`, `style`. Escopo opcional: `fix(ci): restore schema.rb for test prepare`.

Um assunto por commit e por PR.
