
# Specify

Critérios: [criteria/specify.md](../criteria/specify.md). Não escrevas código de produto. Não cries ficheiro de card.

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
