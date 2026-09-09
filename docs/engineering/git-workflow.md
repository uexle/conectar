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
2. PR **para `develop`**. Título em inglês, verbo no início (`Add`, `Fix`, `Update`, `Remove`). Labels na criação (`gh pr create --label`). Corpo no template.
3. CI verde → merge.
4. Release: PR `develop` → `deploy`.
5. Produção: PR `deploy` → `main`.

Dependabot: `chore(deps):`; o título da PR pode ficar no formato do Dependabot. O bot já aplica `dependencies` e, se couber, `ruby` / `github_actions`.

## Labels

Toda PR precisa de pelo menos uma label de tipo **antes de existir no GitHub**. Não criar e “labelar depois”. Combinar quando o assunto for misto (`bug` + `documentation`).

| Assunto | Label |
| --- | --- |
| Feature / produto novo | `enhancement` |
| Correção | `bug` |
| Só documentação | `documentation` |
| Dependências | `dependencies` |
| GitHub Actions / workflows | `github_actions` |
| Gem / código Ruby (PRs de bump) | `ruby` |
| Acessibilidade | `accessibility` |

Não usar em PR de trabalho: `duplicate`, `invalid`, `wontfix`, `question`, `help wanted`, `good first issue` — são de triagem de issue.

`refactor`, `test` e `chore` (fora de deps) usam a label do efeito visível (`enhancement`, `bug`, `documentation` ou `github_actions`). PRs de release (`develop` → `deploy`, `deploy` → `main`) também levam label (`enhancement` se for o lote de produto; `bug` se o lote for só correção).

## Corpo da PR

Toda PR de trabalho usa o template [`.github/PULL_REQUEST_TEMPLATE.md`](../../.github/PULL_REQUEST_TEMPLATE.md). Preencher na criação (`gh pr create --body`). Sem corpo vazio e sem outro formato. Dependabot pode ficar com o corpo que o bot gera.

| Secção | Para avaliar | Como preencher |
| --- | --- | --- |
| **Why** | Se a mudança deve existir | 1–2 frases: problema ou decisão. Sem lista de arquivos. |
| **What** | Se o alcance cabe nesta PR | 2–4 bullets do efeito visível. Um assunto. |
| **Check** | Se dá para aceitar | Checklist do que o revisor ou o CI precisa ver passar. |
| **Notes** | Exceções | Risco, follow-up, o que ficou de fora. Apagar a secção se não houver. |

Título em inglês. Corpo em português, curto. PRs de release usam o mesmo molde, mais curto (Why = o lote; Check = CI verde + `/up` se for `main`).

## Commits

[Conventional Commits](https://www.conventionalcommits.org/), inglês, imperativo, sem ponto final.

Tipos: `feat`, `fix`, `chore`, `docs`, `ci`, `test`, `refactor`, `style`. Escopo opcional: `fix(ci): restore schema.rb for test prepare`.

Um assunto por commit e por PR.
