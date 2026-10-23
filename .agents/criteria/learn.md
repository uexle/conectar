# Critérios — aprendizagem

Promover o que evita o **próximo** erro, não o relato deste. Mínimo: uma linha de guardrail. Máximo: um critério novo por lição. Sem ensaios. Um lote, uma PR.

Pergunta antes de escrever: o próximo agente, neste destino, evitaria a classe de falha? Se o detalhe do incidente não for necessário para isso, descarta. Se for o único jeito de tornar o guardrail acionável, fica uma frase curta — não o passo a passo da correção.

## Quando rodar

Fora do loop. O líder propõe o lote quando há ≥ 5 `learn:pending` ou um programa fecha; roda quando o dono aceita ou pede. Não rodar no `done` de cada issue.

## Fila

Label `learn:pending` na issue `belt` = ainda não documentado. Aberta ou fechada. `ruby .agents/scripts/belt.rb learn-queue`.

Quem marca (`mark-learn {n}`): develop ou review, **só** se houver um guardrail real (não placeholder vazio em “Aprendizados candidatos”). Quem fecha `done` marca se a secção ainda tiver conteúdo e a label faltar.

Quem limpa (`clear-learn {n}`): o lote `/belt-learn`, depois da PR (ou depois de descartar sem guardrail). A próxima run só vê o que chegou entretanto.

## Onde escrever

| Tipo de lição | Destino |
| --- | --- |
| Processo da esteira | `.agents/PROCESS.md` ou `criteria/*.md` |
| Playbook de etapa | `.agents/playbooks/belt-*.md` |
| Convenção Rails reutilizável | `docs/reference/rails.md` (só se for convenção, não um caso) |
| Convenção de teste | `docs/reference/testing.md` |
| “Não inventar” / git | `AGENTS.md` ou `rules/` já existente |
| daisyUI / chrome | `.agents/references/daisyui/` ou `docs/reference/style.md` se for identidade |
| Como documentar | `docs/guides/documentation.md` |

Não criar rule always-apply nova por um caso. Não duplicar o que RuboCop/CI já barram. Não criar inbox no git.

**Preferir controle a prosa.** Se a lição pode virar teste, lint, portão do `belt.rb` ou hook, proponha isso (issue `plataforma`) em vez de mais uma linha de instrução. Prosa sem sensor é a última opção.

## Podar

Cada guardrail novo leva, nas Notes da PR, a issue de origem (`#n`), para poder ser removido depois. Em cada lote: se um guardrail antigo já é garantido por teste/lint/portão ou não se repetiu, remova-o na mesma PR (compact-on-add). Instrução que cresce sem poda piora o desempenho dos agentes.

## Como (lote)

1. Fechadas ainda `human`/`review`/`developing`/`revising` com PR `MERGED` → `finalize` (`status:done`, `mark-learn` se couber)
2. `learn-queue`
3. Ler issues + comentários + PRs
4. Uma PR `documentation` para `develop` com o lote — ou nenhuma, se não houver o que promover
5. `clear-learn` + `log` em cada issue. Não merges

## O que promover

- Restrição ou ponto de atenção reutilizável (“toolbar da listagem aponta à index, nunca a `request.path`”)
- Destino = o doc/playbook/rule onde essa decisão já vive

## O que não promover

- Relato do incidente (“neste PATCH o href ficou `/notes/3`”)
- Passo a passo da correção ou lista de ficheiros tocados
- Gosto pontual da PR (“renomeia esta variável”)
- Facto já canónico nos docs
- Workaround de um flake sem causa (antes: critério de teste na causa, ex. listing em turbo-frame)
