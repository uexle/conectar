---
name: belt-specify
description: >-
  Specifies a conectar belt GitHub issue until it is implementable without
  prior chat: acceptance, out of scope, test plan, PR slice. Writes the
  issue body via belt.rb, never a repo file. Use when status is
  inbox/specifying or /belt-specify.
icon: book-open
color: purple
disable-model-invocation: true
---

# Specify

Critérios: [`.agents/criteria/specify.md`](../../../.agents/criteria/specify.md). Não escrevas código de produto. Não cries ficheiro de card.

## Passos

1. `show {n}` (ou `next` se `/belt` já claimou).
2. `claim {n} --agent {id} --stage specifying` se ainda não houver claim teu.
3. Docs **só** do domínio (`AGENTS.md` tabela).
4. Corpo completo no stdin:

   ```bash
   ruby .agents/scripts/belt.rb edit-body {n} <<'MD'
   # Intenção
   …
   MD
   ```

5. Falta decisão humana → `log`, `release`, `set-status {n} blocked`. Para.
6. Barreira verde → `log`, `release --agent {id}`, `set-status {n} ready`. Para. Sem branch de produto.
