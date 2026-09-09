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
2. PR **para `develop`**. Título em inglês, verbo no início (`Add`, `Fix`, `Update`, `Remove`). Labels e assignee (autor) na criação (`gh pr create --label … --assignee @me`). Corpo no template.
3. CI verde → merge.
4. Release: PR `develop` → `deploy`.
5. Produção: PR `deploy` → `main`.

Dependabot: `chore(deps):`; o título da PR pode ficar no formato do Dependabot. O bot já aplica `dependencies` e, se couber, `ruby` / `github_actions`.

## Labels

Toda PR precisa de pelo menos uma label de tipo **e** o autor como assignee **antes de existir no GitHub**. Não criar e “labelar ou atribuir depois”. Combinar labels quando o assunto for misto (`bug` + `documentation`).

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

Toda PR de trabalho usa o template [`.github/PULL_REQUEST_TEMPLATE.md`](../../.github/PULL_REQUEST_TEMPLATE.md). Preencher na criação (`gh pr create --body --assignee @me`). Sem corpo vazio e sem outro formato. Dependabot pode ficar com o corpo que o bot gera.

| Secção | Para avaliar | Como preencher |
| --- | --- | --- |
| **Why** | Se a mudança deve existir | 1–2 frases: problema ou decisão. Sem lista de arquivos. |
| **What** | Se o alcance cabe nesta PR | 2–4 bullets do efeito visível. Um assunto. |
| **Check** | Se já funciona, antes do merge | O que o autor **já** correu (teste, comando, fluxo). Frase no passado. Não é o que fazer depois do merge. |
| **Notes** | Exceções | Risco, follow-up, o que ficou de fora. Apagar a secção se não houver. |

Título em inglês. Corpo em português, curto. PRs de release usam o mesmo molde, mais curto (Why = o lote; Check = o que já passou: CI nesta PR, `/up` se o lote for para `main` e isso já tiver sido conferido no `deploy`).

## Commits

[Conventional Commits](https://www.conventionalcommits.org/), inglês, imperativo, sem ponto final.

Tipos: `feat`, `fix`, `chore`, `docs`, `ci`, `test`, `refactor`, `style`. Escopo opcional: `fix(ci): restore schema.rb for test prepare`.

Um assunto por commit e por PR.
