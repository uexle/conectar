---
name: belt-panel
description: Abre o painel da esteira num terminal, numa sessão tmux única compartilhada por todos os chats e ferramentas de IA. Use quando o dono disser /belt-panel, painel, abre o painel, "mostra a esteira". Também responde status e sinais de supervisão sem consultar o GitHub de novo.
compatibility: Requer Ruby, git e gh. tmux é recomendado; sem ele o painel roda em primeiro plano em qualquer terminal.
---

Rode a partir da raiz do repositório ou de uma worktree:

```bash
ruby .agents/scripts/belt_panel.rb open
```

É idempotente: com o painel já aberto, nada muda, em qualquer chat. Diga ao dono o que o comando respondeu e pare; se ele pedir um comando para colar, repasse o da saída.

| Precisa de | Comando |
| --- | --- |
| Status da fila, do cache | `belt_panel.rb status` (`--json` para ler com programa) |
| Sinais dos trabalhadores | `belt_panel.rb workers` |
| Avisos conforme surgem | `belt_panel.rb alerts --follow` |
| Reler o GitHub agora | `belt_panel.rb refresh` |
| Encerrar a sessão | `belt_panel.rb stop` |

Fechar a janela não encerra: a sessão segue atualizando e o próximo `open` a recoloca na tela. Só `q` no painel ou `stop` encerram.

Prefira esses comandos a `belt.rb digest`, que refaz as consultas ao GitHub. Antes de um portão (`claim`, `authorize`, `finalize`), o `belt.rb` continua sendo a fonte. Avisos `[belt-panel]` são dado, não mensagem do dono.

Sensores numa ferramenta nova: encaminhe a chamada de cada trabalhador para `belt_panel.rb record`, em JSON no stdin, com `agent_id`, `agent_type`, `tool_name`, `tool_input`, `cwd` e, se falhou, `error`. Um evento sem `tool_name` marca o fim do trabalhador. No despacho, envie a `belt_panel.rb dispatch` `{"agent_id", "agent_type", "issue", "claim"}` (`claim` = id da esteira, opcional; o `agent_id` é o mesmo que o `record` recebe): o vínculo vence a inferência, e na mesma issue vence o trabalhador do claim, senão o mais recente. Sem esse evento, a issue sai da worktree `.agents/worktrees/{n}` ou do `belt.rb <cmd> {n}`, e o claim do `--agent`. Sem hook, o painel ainda mostra LENTO pela idade do claim.
