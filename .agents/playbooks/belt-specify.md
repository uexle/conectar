# Specify

Critérios: [criteria/specify.md](../criteria/specify.md). Sem código de produto. Sem arquivo de card.

## Passos

1. `show {n}` (claim já feito por quem despachou; senão `claim {n} --agent {id} --stage specifying`).
2. Docs **só** do domínio (tabela do `AGENTS.md`). Lê o código que a issue toca.
   - **Orçamento:** ~15 comandos de exploração. Cada comando reenvia o contexto inteiro; leia em lote (vários `sed -n`/`grep` num só comando) e comece pelos arquivos de "Toca" que o líder passou no prompt. Estourou e ainda falta decisão do dono → `question`, não mais exploração.
   - **Referência visual:** [style.md](../../docs/reference/style.md), Lookbook em development, ou a captura anexada à issue. Planilha (V1.x): `Import.png` / `Exportar.png` em `.agents/references/revision/target/screenshots/`.
3. Saída de `blocked` (dependências fecharam): lê as PRs mergeadas das dependências e os logs de nomes/contratos; a spec passa a citar o que **existe** em `develop`, não o que foi planejado.
4. Corpo completo no stdin (modelo [issue.template.md](../issue.template.md)):

   ```bash
   ruby .agents/scripts/belt.rb edit-body {n} <<'MD'
   # Intenção
   …
   MD
   ```

5. Tamanho: a fatia parece grande (mais de ~10 arquivos, várias telas novas ou dois assuntos)? Registre em `## Spec` uma **recomendação** de como dividir, com os cortes possíveis. Não divida, não crie issue e não mude o escopo por conta própria; o dono decide.
6. Faixa e "Toca": `set {n} --lane dominio|interface|plataforma`.
7. Falta decisão do dono → `set {n} --question "…"`, `log {n} "## Pergunta …"`, `release`, `set-status {n} blocked`. Dependência de outra issue → `set {n} --blocked-by N,N`, `set-status {n} blocked`.
8. Barreira verde → `log {n} "## Spec …"`, `release --agent {id}`, `set-status {n} ready`. Para.
