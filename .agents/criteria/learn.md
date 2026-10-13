# Critérios — aprendizagem

Promover o que evita o **próximo** erro, não o relato deste. Mínimo: uma linha de guardrail. Máximo: um critério novo. Sem ensaios.

Pergunta antes de escrever: o próximo agente, neste destino, evitaria a classe de falha? Se o detalhe do incidente não for necessário para isso, descarta. Se for o único jeito de tornar o guardrail acionável, fica uma frase curta — não o passo a passo da correção.

## Quando correr

- Issue passou a `done` e tem “Aprendizados candidatos” ou a PR teve review humana substancial
- O mesmo erro apareceu duas vezes (política já em `docs/README.md`)
- Você pediu `/belt-learn`

## Onde escrever

| Tipo de lição | Destino |
| --- | --- |
| Processo da esteira | `.agents/PROCESS.md` ou `criteria/*.md` |
| Skill de etapa | `.cursor/skills/belt-*/SKILL.md` (ou reference ao lado) |
| Convenção Rails reutilizável | `docs/reference/rails.md` (só se for convenção, não um caso) |
| Convenção de teste | `docs/reference/testing.md` |
| “Não inventar” / git | `AGENTS.md` ou rule já existente |
| daisyUI / chrome | skill `daisyui` ou `style.md` se for identidade |

Não criar rule always-apply nova por um caso. Não duplicar o que RuboCop/CI já barram.

## Como

1. Ler corpo e comentários da issue, review da PR
2. `belt.rb log {n}` com o **guardrail** (uma frase), destino, patch proposto, porquê
3. Parar. Aplicar só depois do seu sim
4. Depois do sim: patch mínimo numa PR `documentation`; outro `log` com o URL da PR. Não criar inbox no git

## O que promover

- Restrição ou ponto de atenção reutilizável (“toolbar da listagem aponta à index, nunca a `request.path`”)
- Destino = o doc/skill onde essa decisão já vive

## O que não promover

- Relato do incidente (“neste PATCH o href ficou `/notes/3`”)
- Passo a passo da correção ou lista de ficheiros tocados
- Gosto pontual da PR (“renomeia esta variável”)
- Facto já canónico nos docs
- Workaround de um flake sem causa (antes: critério de teste na causa, ex. listing em turbo-frame)
