# Git: branches, commits e PRs

Desenvolvimento **sempre** entra em `develop` primeiro. Não misturar este arquivo com produto nem com o YAML do CI.

## Branches

| Branch | Papel |
| --- | --- |
| `develop` | Integração. Toda PR de trabalho aponta para cá. |
| `deploy` | Staging do que vai a produção. Recebe merge de `develop` quando for organizar um release. |
| `main` | Produção. Recebe merge de `deploy`. **Push em `main` dispara o deploy** (quando o CD estiver ligado). |

Não commitar direto em `main` nem em `deploy`.

## Fluxo

1. Atualize `develop` e crie a branch (`feat/…`, `fix/…`, `chore/…`).
2. Abra PR **para `develop`**. Título em inglês, começando com verbo (`Add`, `Fix`, `Update`, `Remove`).
3. CI verde → merge.
4. Release: PR `develop` → `deploy`.
5. Produção: PR `deploy` → `main` → deploy automático.

Dependabot: prefixo `chore(deps):`; o título da PR pode ficar no formato do Dependabot.

## Commits

[Conventional Commits](https://www.conventionalcommits.org/), inglês, imperativo, sem ponto final.

Tipos: `feat`, `fix`, `chore`, `docs`, `ci`, `test`, `refactor`, `style`. Escopo opcional: `fix(ci): restore schema.rb for test prepare`.

Um assunto por commit e por PR (git separado de produto, produto separado de infra).
