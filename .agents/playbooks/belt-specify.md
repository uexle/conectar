# Specify

Critérios: [criteria/specify.md](../criteria/specify.md). Sem código de produto. Sem arquivo de card.

## Passos

1. `show {n}` (claim já feito por quem despachou; senão `claim {n} --agent {id} --stage specifying`).
2. Docs **só** do domínio (tabela do `AGENTS.md`). Lê o código que a issue toca.
3. Saída de `blocked` (dependências fecharam): lê as PRs mergeadas das dependências e os logs de nomes/contratos; a spec passa a citar o que **existe** em `develop`, não o que foi planejado.
4. Corpo completo no stdin (modelo [issue.template.md](../issue.template.md)):

   ```bash
   ruby .agents/scripts/belt.rb edit-body {n} <<'MD'
   # Intenção
   …
   MD
   ```

5. Faixa e "Toca": `set {n} --lane dominio|interface|plataforma`.
6. Falta decisão do dono → `set {n} --question "…"`, `log {n} "## Pergunta …"`, `release`, `set-status {n} blocked`. Dependência de outra issue → `set {n} --blocked-by N,N`, `set-status {n} blocked`.
7. Barreira verde → `log {n} "## Spec …"`, `release --agent {id}`, `set-status {n} ready`. Para.
