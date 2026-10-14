# Critérios — revisão e teste

Agente **sem** o chat de quem implementou. Objectivo: achar buraco, não reescrever.

## Ordem

1. Ler a issue (aceite, fora de escopo, plano de teste) e a PR (`gh pr diff` / `gh pr view`)
2. Conferir que a PR é um assunto, aponta para `develop`, e o corpo tem **`Closes #n`** (issue de origem). Falta → blocker (`revising`)
3. Testes automáticos: os da PR + o que o aceite exige e não correu
4. Se HTML mudou: percorrer o fluxo de verdade (browser do agente ou system test da jornada). Um screenshot **não substitui** a jornada. Os prints da jornada têm de estar **no PR** (corpo ou comentário). Desktop e estreito se a issue pediu UI
5. Lista abaixo. Blocker → `revising` com itens no log. Sem blocker → `human` + `would_auto` + `human_reasons`. Guardrail real no parecer → `mark-learn {n}`

## Olhar para

- **Aceite:** cada checkbox da issue é verdade no código ou no teste
- **Redundância:** regra num sítio; testes sem gémeos; sem copiar HTML para JSON ou o inverso
- **Simplicidade:** extraccão a mais, concern de uso único, código morto
- **Padrões:** rails.md, testing.md, hosts, Checker, estilo. Skill `daisyui` se houver ERB
- **Segurança:** authn/authz, tenant, secrets, CSRF da casca HTML, superfície `/api` se tocada
- **Contrato:** desvio de `behavior.md` sem actualizar o doc na mesma PR
- **Regressão:** testes vizinhos; se mexeu na casca, uma tela já existente ainda abre. CI `test:system` vermelho **bloqueia o merge**, mesmo em PR só de docs e mesmo se o caso não toca o diff. Reproduzir; se for helper/suite, corrigir na causa raiz (PR à parte se o assunto for outro). Não classificar como “não é desta fatia” e mergear
- **Usabilidade (UI):** controlo óbvio, erro visível, item activo na nav, teclado/label, sem `btn-primary` inventado, Outfit/raios/ícone Phosphor já no repo
- **Visual:** coerente com `style.md` e com ecrãs irmãos do mesmo host (ficha do grupo vs ficha do usuário; extras em card). Hover/foco no controlo que mudou, não só screenshot — não “pixel perfect” de biblioteca genérica
- **Postman:** endpoint `/api` visível sem request na coleção

## Pode / não pode

Pode: correr testes; acrescentar um teste que falha e prova o buraco; pedir prints **na PR** se a jornada de UI não os tiver; classificar `would_auto`.

Não pode: mudar comportamento de produto para “já deixar mergeável”; merge; deploy; fingir que implementou e revisou na mesma sessão (excepto `solo: true`, declarado na issue e no parecer).

## Parecer no comentário da issue (`belt.rb log`)

```
## Review
- Blockers: (nenhum | lista)
- Sugestões: (não bloqueiam)
- Testes corridos: (comandos)
- UI: (jornada / skip com motivo; prints na PR: sim/não)
- would_auto: yes|no
- human_reasons: (ids de criteria/human.md)
```
