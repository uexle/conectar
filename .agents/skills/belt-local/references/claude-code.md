# Sessão local no Claude Code

| No playbook | No Claude Code |
| --- | --- |
| Revisor com contexto limpo | Agent tool, `subagent_type: belt-reviewer`, `description: #{n} review`, com o prompt do trabalhador de `belt-lead.md`. A conclusão chega como notificação: não faça polling |
| Nível do revisor | Padrão do agente (Opus, esforço alto). Docs/chore sem lente crítica e re-revisão cujo delta não toca lente crítica: `model: sonnet`, `effort: medium` |
| Nível desta sessão | O modelo que o dono escolheu. Develop com lente crítica (auth, tenant, dados, contrato público, esteira) num modelo de execução → sugira ao dono trocar para Opus no seletor do app; não troque sozinho |
| Busca dentro da etapa | Agent tool, `subagent_type: Explore` |
| Pergunta ao dono com opções | AskUserQuestion, recomendação primeiro |
| Fases visíveis ao dono | A lista de tarefas do app: Spec, Develop, Review, Fecho (só as que faltam) |
| Worktree | A do playbook (`.agents/worktrees/{n}`), com caminhos absolutos ou `git -C`. Não use EnterWorktree nem `isolation: worktree`, que o `finalize` não limpa |
| Servidor da jornada | Bash com `run_in_background: true` e `PORT=$((3000+{n})) bin/dev` na worktree; mate-o no fim. Nunca o `bin/dev` da raiz |
| Esperar CI ou merge `--auto` | Bash em segundo plano com `gh pr checks {pr} --watch`, depois `belt.rb pr-state {n}`. Sem `sleep` em primeiro plano |
| Painel | Skill `belt-panel`. A issue reservada aparece como sessão local; o revisor, como trabalhador |

`.claude/settings.json` nega push em `main`/`deploy`, force-push, merge `--admin` e leitura de secrets.
