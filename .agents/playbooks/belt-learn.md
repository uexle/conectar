# Learn (lote, manual)

Critérios: [criteria/learn.md](../criteria/learn.md). **Não** entra no loop. O líder propõe quando há ≥ 5 `learn:pending` ou um programa fecha; roda quando o dono aceita (ou pede).

Fila = issues `belt` + `learn:pending` (abertas ou fechadas). Não leias `.agents/board/` nem `.agents/learnings/`.

## Passos

1. Fechadas ainda sem `status:done` e com PR `MERGED` (`board` **por finalizar**): playbook `belt-human` `finalize` em cada uma (`mark-learn` se couber).
2. `ruby .agents/scripts/belt.rb learn-queue`
3. Vazio (`idle`) → uma linha e **para**. Não inventes produto nem docs.
4. Para cada issue da lista: `show {n}` + comentários + PR no meta, se houver. Distila **guardrails** (learn.md). Descarta relato de incidente, facto já canónico, gosto pontual.
5. Se **nada** promover: `clear-learn {n}` e `log {n} "learn: sem guardrail"` em cada uma. Sem PR vazia. Para.
6. Branch a partir de `origin/develop`: `docs/belt-learn-{YYYYMMDD}`. Um assunto: só os guardrails do lote. Destino = o doc/playbook onde a decisão já vive.
7. PR `documentation` para `develop`. Título em inglês; corpo no template (Why = lote desde a última run; What = bullets dos guardrails; Check = issues lidas; Notes = o que foi descartado e porquê). Label `documentation` + assignee na criação. Referir os `#n` no corpo.
8. Para cada issue do lote: `clear-learn {n}` e `log {n}` com o URL da PR (ou “descartado: …” se não entrou no patch).
9. A PR passa por review independente como qualquer outra (a esteira é crítica: `would_auto: no`). **Não merges.** Não rearma `/belt`.
