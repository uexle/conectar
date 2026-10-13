# Iterações do desenho da esteira

Pedido original (2026-10-13): fila com estado visível; etapas separadas; WIP > novo; merge humano; skills que aprendem; entrada manual.

## v1 (ficheiro no git)

Cards em `.agents/board/`; issue GitHub opcional. Falhou para Cloud Agents em branches divergentes: cada checkout via uma fila diferente. Spec no git misturava demanda com código.

## v2 (issue canónica)

Pedido: spec e qualquer detalhe da demanda **fora** do repositório; dois Cloud Agents em `/belt` (loop **padrão da skill**, sem `/loop` à mão); um claim por etapa; paralelo entre demandas; `next` escolhe a etapa.

- Fonte de verdade: GitHub Issue `belt` (labels + `belt-meta` + comentários)
- `belt.rb` só fala com `gh`
- Claim com `nonce` (dois agentes, mesmo user GitHub)
- Quem desenvolveu não puxa o próprio `review`
- No git permanece só o processo (skills, critérios, script)
- Learn em lote, fora do loop: label `learn:pending` + `/belt-learn` manual (uma PR `documentation` desde a última run)
