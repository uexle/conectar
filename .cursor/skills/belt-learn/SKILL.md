---
name: belt-learn
description: >-
  Turns review findings on a conectar belt GitHub issue into a proposed
  one-line skill or criteria update. Posts the proposal as an issue
  comment; applies to the repo only after explicit human approval. Use
  after an issue is done, when a mistake repeated, or /belt-learn.
icon: book-open
color: yellow
disable-model-invocation: true
---

# Learn

Critérios: [`.agents/criteria/learn.md`](../../../.agents/criteria/learn.md). Candidatos e proposta: **comentário na issue**, não `.agents/learnings/inbox/`. Guardrail no destino canónico — não o relato do incidente.

## Sem aprovação

1. `show {n}` + comentários + review da PR.
2. `ruby .agents/scripts/belt.rb log {n}` com lição, destino (path), patch proposto, porquê.
3. Parar.

## Com aprovação explícita desta proposta

1. Patch mínimo no destino (skill, `criteria/`, `AGENTS.md`, doc de convenção).
2. PR `documentation` para `develop`.
3. `log {n}` a apontar a PR.
