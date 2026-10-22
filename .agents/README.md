# Esteira de agentes

A **demanda** (spec, estado, claim, log) vive no GitHub, não no git. Processo: [PROCESS.md](./PROCESS.md). Critérios: [criteria/](./criteria/). Playbooks: [playbooks/](./playbooks/). Vista: [issues `belt`](https://github.com/uexle/projeto-api/issues?q=is%3Aopen+label%3Abelt).

## Como usar (você)

Abra **uma** sessão de agente e diga `/belt` (ou "esteira"). Ela vira o **líder** ([belt-lead](./playbooks/belt-lead.md)): é com ela que você fala, e ela despacha trabalhadores com contexto limpo para especificar, construir e revisar em paralelo, uma faixa por vez.

| Você diz | O líder faz |
| --- | --- |
| "quero X" / cola uma lista de demandas | Reformula, pergunta o que falta, fatia, mostra as issues e cria |
| "status" | `digest`: o que depende de você, o que anda, a fila |
| "pode mergear #n" | `authorize` → merge para `develop`, finaliza, limpa |
| "devolve #n: …" | Registra `revise`; um construtor corrige |
| "toca sozinho" | Agenda ciclos enquanto você está fora |
| "para" | Para de despachar; trabalhadores em curso terminam a etapa |
| (nada) | Supervisiona: trabalhador em loop, com erros seguidos, parado, lento ou fora do caminho é direcionado, substituído ou escalado a você |

Para acompanhar sem perguntar: no Claude Code, o mod `belt-panel` mostra uma barra acima do prompt (um traço fino com o fluxo por etapa e uma linha de resumo: decisões suas, quantos rodam, alertas, fila, e o botão **Abrir painel**) e o painel `/belt-panel` ao lado do chat: aprendizado pendente, para você, em andamento (barra de tempo contra o orçamento) e fila por etapa, cada etapa com a sua cor. O texto quebra de linha na largura do painel e nada é cortado. Os botões só preenchem o prompt ("pode mergear #n", "direcione o trabalhador…"); quem confirma é você.

Para tocar **uma** issue você mesmo, de ponta a ponta, sem o líder: `/belt-local #n` (ou "puxa a #n aqui") roda [belt-local](./playbooks/belt-local.md) na sua sessão e reserva a issue (`hold`): com outros agentes rodando, nenhum a pega enquanto ela for sua. Spec e develop conversando com você, mesmos critérios e portões; a review continua com um revisor de contexto limpo, e o merge espera o seu "pode mergear".

Pelo GitHub também vale: `merge:ok`, Approve ou merge seu; Request changes, label `revise` ou comentário `revise`. Sessões extras por faixa (modo B): `/belt --lane interface` numa outra sessão roda o loop autônomo [belt](./playbooks/belt.md) só nessa faixa.

## Comandos

```bash
ruby .agents/scripts/belt.rb digest
ruby .agents/scripts/belt.rb board
ruby .agents/scripts/belt.rb next --agent {id} [--lane dominio|interface|plataforma]
ruby .agents/scripts/belt.rb show 42
ruby .agents/scripts/belt.rb authorize 42 --agent {id-do-líder}
ruby .agents/scripts/belt.rb learn-queue
```

Lista completa: `ruby .agents/scripts/belt.rb` sem argumentos. Custo e contexto das sessões (a cada ~10 issues): `ruby .agents/scripts/session_cost.rb` ([PROCESS.md](./PROCESS.md) § Contexto e custo).

## No git vs no GitHub

| No git (processo) | No GitHub (demanda) |
| --- | --- |
| Playbooks, critérios, `belt.rb`, adaptadores de ferramenta | Spec, aceite, status, faixa, claim, log, `would_auto` |
| Código e PRs de produto | Issue `belt` + labels `status:*` / `priority:*` / `lane:*` / `learn:pending` / `merge:ok` / `revise` |

Adaptadores (só apontam para cá, não duplicam procedimento): Claude Code em `.claude/skills/belt/`, `.claude/skills/belt-local/`, `.claude/agents/` e `.claude/plugins/belt-panel/`. Deploy: [playbooks/deploy.md](./playbooks/deploy.md), fora da esteira. Nunca `main`.
