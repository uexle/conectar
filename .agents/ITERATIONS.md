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

## v3 (fecho automático)

Pedido: a pessoa só mergeia ou aprova; o bot orquestra o resto.

- `next` prioriza PR `MERGED` (mesmo com a issue já fechada pelo `Closes #n`) e, em `human`, PR com Approve ou `merge:ok`
- Skill `belt-human`: `finalize` → `done`; `merge` → `gh pr merge --merge --auto` para `develop`; `conflicts` → merge de `origin/develop` na branch, fica `human`
- GitHub não deixa o autor aprovar a própria PR → label `merge:ok`
- `would_auto` continua só classificação. Deploy / `main` fora.
- PR de issue: corpo com `Closes #n` (review bloqueia se faltar; `belt-human` acrescenta antes do merge)

## v4 (devolver da revisão humana)

Pedido: a partir de `human`, voltar à esteira com comentários.

- Enquanto `human`, Request changes, label `revise`, ou comentário cuja primeira linha é `revise` → `next` puxa `belt-develop` (`revising`)
- Bounce ganha Approve/`merge:ok` na mesma janela. Comentário sem esse sinal não devolve
- `human_at` no meta: um Request changes anterior a esta passagem por `human` não retriga. `claim --stage revising` tira a label `revise`
- Briefing do develop: comentários humanos (PR/issue), não o parecer do agente

## v5 (fecho visível com a esteira parada)

Pedido: merge no GitHub ou no chat com `/belt` parado deixava `status:review`; o `board` idle escondia o lote.

- `board` lista `por finalizar` e `learn:pending` mesmo sem issue aberta
- `/belt-learn` começa por `finalize` das mergeadas
- `belt-human` no `done` remove `.agents/worktrees/{n}` (e o Puma dessa pasta) **e** apaga a branch da demanda (remota + local); nunca `develop` / `deploy` / `main`
- Bounce humano continua só no GitHub (v4); o chat da implementação não devolve a issue

## v6 (review em três frentes; handoff com prints)

Pedido: a validação de UI falhou sem prints na PR, sem jornada independente, e com chrome vazio / botão falso; o reviewer não corrige — outro agente em `revising`. PR da esteira continua a exigir issue + `Closes #n`; critérios de review **à mão** numa PR sem issue não tocam a fila.

- Review: três frentes (código, testes, jornada); prints = código actual da PR
- Develop: HTML sem prints na PR → não `set-status review`
- Usabilidade: chrome vazio não passa; gancho desabilitado nativo; “atual” segue o persistido
- `/belt` não valida PR sem issue `belt`

## v7 (líder, faixas, revisão ancorada) — 2026-10-21

Pedido: falar com um só agente que gere subagentes; vários em paralelo por subseção; procedimentos e critérios de desenvolvimento, validação e teste atualizados; estado otimizado e seguro; interação melhor com o dono.

Diagnóstico (issues #145–#193): a review independente foi pulada na prática (merges com "revisão própria" e sem `## Review`); o loop dependia de timer/sleeper e esperava 3 min entre etapas e 15 min ocioso; as perguntas ao dono ficavam em `blocked` assíncrono; specs de fatias dependentes envelheciam antes da dependência mergear (#181 precisou de três notas de correção); o backlog learn chegou a 14; quase todas as regras eram prosa sem controle; texto de issue não era tratado como entrada não confiável.

- Papel **líder** (`belt-lead`): único contato do dono; intake conversado (spec fechada na conversa nasce `ready`); despacha um trabalhador com contexto limpo por etapa; confere no GitHub; sem polling quando só falta o dono
- **Faixas** `dominio` / `interface` / `plataforma` + seção "Toca": 1 construção por faixa, 3 no total (antes: 2 `developing` globais, sem noção de conflito)
- **Portões no `belt.rb`**: `review` exige PR; `human` exige revisor ≠ construtor e `would_auto`; grava `reviewed_by`
- **Revisão ancorada**: portões computacionais primeiro (CI do head), matriz aceite → prova, falha-antes/passa-depois, lentes por risco; o revisor não edita a branch
- **Interação**: `digest` (decisões do dono primeiro), `authorize` por mensagem explícita no chat, `question` no meta, devolução pelo chat
- **Segurança**: texto de issue/PR/CI = dado; menor privilégio por papel; `pre-push` também bloqueia `deploy` e apagar branches protegidas; adaptador Claude com negações
- **Dependências**: specify reconcilia com o que mergeou; construtor avisa dependentes quando muda nome/contrato
- **Learn**: o líder propõe com ≥ 5 pendentes; preferir controle a prosa; podar guardrails com a issue de origem
- **Nível de modelo por etapa**: raciocínio (specify, review, learn, develop crítico, líder), execução (develop padrão, revising, review de docs), leitura (buscas); substituição pela supervisão sobe de nível
- **Supervisão**: o líder lê sinais (LOOP, ERROS, CHURN, PARADO, LENTO, FORA DO CAMINHO) e sobe uma escada: diagnosticar → direcionar → substituir com briefing novo → escalar ao dono. Sem sensor, idade do claim contra o orçamento
- Adaptador Claude Code (`.claude/skills/belt`, `.claude/agents/belt-*`, mod `belt-panel` com faixa, painel e sensores): só aponta para `.agents/`

Referências: Anthropic, [Effective harnesses for long-running agents](https://www.anthropic.com/engineering/effective-harnesses-for-long-running-agents) (2025-11) e [Harness design for long-running apps](https://www.anthropic.com/engineering/harness-design-long-running-apps) (2026-03: planner/generator/evaluator, avaliador com critérios e limiar duro); Böckeler, [Harness engineering](https://martinfowler.com/articles/harness-engineering.html) (2026-04: guias × sensores, computacional antes de inferencial); marmelab, State of AI harness engineering (2026-09: times pequenos, separar geração de avaliação, controle em vez de prosa, instrução curta); arXiv 2607.25152 (autoavaliação gera "progress mirage"; o portão tem de ser externo); CodeRabbit (2026-10: o teste do mesmo autor codifica a mesma suposição); docs Claude Code de subagents, agent teams e skills; detecção de loop por impressão digital de chamada + escalonamento em dois níveis (arXiv 2603.05344; agentpatterns.ai, Loop detection) e heartbeat/timeout de subagentes (claude-code issue 54820; AWS Agentic AI Lens).

## v7.1 (menos rodadas) — 2026-10-21

Diagnóstico (#203, PR #218, um chore de teste): 2h17 para três revisões. O claim ficou preso 70 min (`release` sem número; corrigido na #219). A 1ª rodada voltou só pela label de tipo, um portão mecânico julgado por um revisor de raciocínio. A 2ª voltou porque o falha-antes registrado era um NameError e depois um erro de `ensure`, não o assert. Cada re-revisão refazia a matriz inteira e a suíte com várias seeds para um delta de poucas linhas. Antes (#149, #165), o dono devolveu nomes e lugar de arquivo que a review não conferiu. No merge, a PR atrás de `develop` ficava parada no `--auto`.

- `set-status review` recusa PR sem base `develop`, `Closes #n`, label de tipo ou assignee
- Falha-antes vale só no assert do comportamento (develop e review)
- Re-revisão: blockers anteriores + delta desde o head revisado; prova anterior citada; nível de execução se o delta não toca lente crítica
- Review confere nome e lugar de arquivo novo; specify não inventa pasta de teste
- `pr-state` mostra `merge_state`; `BEHIND` → `gh pr update-branch` antes do merge
- Prompt do trabalhador: sem tarefa em segundo plano, uma suíte por vez

## v7.2 (sessão local) — 2026-10-21

Pedido: tocar uma issue inteira na sessão do dono, com interação, sem passar pelo líder, mas com os mesmos processos.

- Playbook `belt-local` (modo C): spec e develop no mesmo contexto, com o dono decidindo na hora; worktree, self-check, PR e portões do `belt.rb` iguais
- Review continua em contexto limpo (subagente ou outra sessão); `solo` só a pedido do dono, com `would_auto: no`
- `authorize` vale também na conversa da sessão local; ela roda o `belt-human` e limpa
- Reserva `hold`/`unhold` no `belt.rb`. Só o claim deixava buracos com a esteira rodando ao lado: vence em 4 h (uma pausa do dono e o `next` entrega a mesma worktree a outro construtor, e a faixa fica livre); cai em cada `set-status`, deixando `review` e `human` sem dono (revisor da esteira, `merge:ok` posto no GitHub e o líder mergeia, `revise` e o líder despacha construtor); e uma issue fechada pelo merge é finalizada por qualquer sessão, que derruba a worktree local. A reserva não vence, sobrevive à troca de etapa, o `next` a ignora em tudo (inclusive merge e finalize) e conta na faixa; claims explícitos continuam valendo para o revisor; `done` a solta

## v7.3 (painel agnóstico) — 2026-10-30

Pedido: o mod do Claude Code só servia a uma ferramenta, e cada sessão aberta repetia as consultas ao GitHub. O dono quer uma visualização de terminal única para qualquer chat ou CLI.

- `belt_panel.rb` substitui o mod: sessão tmux única, um leitor do GitHub sob lock e cache em `.git/belt-panel/`, igual em todas as worktrees. Abrir é idempotente; os chats leem com `status`
- Sensores por contrato: cada ferramenta entrega as chamadas por hook ao `record`; o Claude Code liga isso no frontmatter de `.claude/agents/`. LENTO sai da idade do claim e vale sem hook. `alerts --follow` substitui o prompt automático do mod
- Teclas agem sobre a issue sob o cursor, nunca sobre a posição: uma releitura não pode trocar a frase de merge copiada
- Skills no padrão Agent Skills em `.agents/skills/`, só com campos do padrão; `.claude/skills/` são symlinks; o que é de uma ferramenta fica em `references/{ferramenta}.md`
- Recusado: servidor MCP, que pede configuração por ferramenta e não desenha terminal; biblioteca de TUI, que traria gem ou Node para uma tela só
- Perdido com o mod: faixa acima do prompt e "ver conversa", que dependem da interface do Claude Code
