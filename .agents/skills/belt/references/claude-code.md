# Esteira no Claude Code

| No playbook | No Claude Code |
| --- | --- |
| Especificador (specify) | Agent tool, `subagent_type: belt-specifier` (Opus, esforço alto, sem Edit/Write), em segundo plano, com o prompt do trabalhador de `belt-lead.md` |
| Construtor (develop, revising) | Agent tool, `subagent_type: belt-builder` (Sonnet, esforço médio), em segundo plano |
| Revisor | Agent tool, `subagent_type: belt-reviewer` (Opus, esforço alto, sem Edit/Write), em segundo plano |
| Nível de modelo (PROCESS § Nível de modelo por etapa) | Raciocínio = `opus`; execução = `sonnet`; leitura = `haiku` (subagente `Explore` dentro de uma etapa). Fable não entra na esteira |
| Subir o construtor (lente crítica, bug de causa desconhecida, substituição pela supervisão) | No despacho do `belt-builder`, passe `model: opus` e `effort: high` no Agent tool |
| Descer o revisor (docs/chore sem lente crítica) | No despacho do `belt-reviewer`, passe `model: sonnet` e `effort: medium` no Agent tool |
| Esperar trabalhadores | Não faça polling: a conclusão de cada subagente chega como notificação |
| Descrição da tarefa `#{n} {stage}` | `description` do Agent tool. O hook `PostToolUse` do `Agent` em `.claude/settings.json` lê a descrição e o `agentId` do despacho em segundo plano e liga o trabalhador à issue e ao claim (`Agent id:` do prompt) por `belt_panel.rb dispatch` |
| Sensor da supervisão | `belt_panel.rb workers`. Os hooks no frontmatter de `.claude/agents/belt-*.md` alimentam o `record`; o `PostToolUse` do `Agent` em `.claude/settings.json` liga cada trabalhador à issue por `belt_panel.rb dispatch` |
| Aviso de sensor | Ao despachar o primeiro trabalhador, deixe `belt_panel.rb alerts --follow` na ferramenta Monitor: cada sinal novo chega como notificação. Encerre-a quando ninguém mais rodar |
| Direcionar um trabalhador | SendMessage para o nome ou id do subagente |
| Parar um trabalhador | TaskStop com o id do subagente |
| Painel do dono | Skill `belt-panel` |
| Agendar ciclo ("toca sozinho", modo B) | `/loop` dinâmico ou o wakeup agendado; sem eles, CronCreate |
| Lista de tarefas visível ao dono | A lista de tarefas do app, uma linha por issue em curso |
| Worktree | A do playbook (`.agents/worktrees/{n}`); não use `isolation: worktree`, que o `finalize` não limpa |

Despache trabalhadores independentes na mesma mensagem para rodarem em paralelo, até os limites de faixa do PROCESS §5. Agent teams (experimental) não são necessárias: subagentes bastam e retomam pelo estado na issue.

Hook de `.claude/settings.json` também dispara dentro dos subagentes: subcomando que só observa o líder é idempotente e não reusa o caminho que conta chamadas. Antes de ler um campo de hook, confirmar na doc oficial em que evento ele chega.

`.claude/settings.json` nega push em `main`/`deploy`, force-push, merge `--admin` e leitura de secrets.
