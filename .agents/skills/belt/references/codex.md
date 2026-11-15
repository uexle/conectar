# Esteira no Codex

Este arquivo traduz as primitivas; processo e passos continuam em `PROCESS.md` e nos playbooks. As skills são descobertas em `.agents/skills`; `.claude/settings.json` e `.claude/agents/` não configuram o Codex. Não é necessário copiar playbooks nem criar chats visíveis ao dono para cada trabalhador.

## Despacho e isolamento

A invocação da belt autoriza a delegação prevista no processo. Use as ferramentas efetivamente expostas na sessão:

| Operação | Codex com ferramentas `collaboration` |
| --- | --- |
| Uma etapa | `spawn_agent`, sempre `fork_turns: "none"`, `model` e `reasoning_effort` explícitos conforme a tabela abaixo |
| Identificação | `task_name` único como `belt_123_review_ab12`; prompt inclui `#{n} {stage}`, papel, agent id e caminho absoluto da checkout |
| Briefing | Prompt canônico de `belt-lead.md`; acrescente os limites do papel do PROCESS e a leitura deste adaptador. Não encaminhe o histórico do líder |
| Esperar | Notificação de conclusão ou `wait_agent`; não repetir consultas sem mudança |
| Direcionar / parar | `send_message` / `interrupt_agent`; confirme parada antes de liberar claim ou substituir |
| Conferir capacidade | `list_agents` e limites da sessão; limite efetivo é o menor entre vagas da ferramenta e WIP do PROCESS |

Construtor trabalha somente na worktree designada. Especificador não escreve código; revisor pode usar scratch para testes, mas não corrige a PR nem mergeia. Essas restrições são instruções do papel, não uma garantia de sandbox separado. Sem primitiva que garanta contexto novo, use sessão nova com o prompt canônico. Não use herança integral de conversa como substituto.

## Modelos e custo

Escolha operacional em **01/11/2026**, não equivalência comprovada por benchmark deste projeto. Capacidades: [modelos Codex](https://learn.chatgpt.com/docs/models), [Sol](https://developers.openai.com/api/docs/models/gpt-6.1-sol), [Terra](https://developers.openai.com/api/docs/models/gpt-6.1-terra), [Luna](https://developers.openai.com/api/docs/models/gpt-6-luna). Preços de referência: [OpenAI](https://developers.openai.com/api/docs/pricing) e [Claude](https://platform.claude.com/docs/en/about-claude/pricing), API Standard, contexto curto, USD por milhão de tokens:

| Nível / referência Claude atual | Modelo Codex | Entrada / saída / leitura de cache | Objetivo |
| --- | --- | --- | --- |
| Raciocínio / Opus 5.5 | `gpt-6.1-sol` | 2 / 10 / 0,10 | Planejamento, revisão independente, código novo e lentes críticas; prioriza capacidade em código sem pagar o topo de linha |
| Execução / Sonnet 5.5 | `gpt-6.1-terra` | 1 / 5 / 0,05 | Docs, ajustes mecânicos e revising dirigido; suporta ferramentas, mas sua adequação ao código do projeto precisa ser medida |
| Leitura / Haiku 5.5 | `gpt-6-luna` | 0,10 / 0,50 / 0,01 | Busca e resumo delimitados; não decide aceite nem substitui review |

Esforço é o da linha da etapa no PROCESS: raciocínio alto ou médio, execução médio, leitura baixo. Não usar `xhigh`/`max` como padrão. Escalada de execução troca Terra por Sol; Sol que volta a travar escala ao dono. Astra **não** é equivalente automático: 10/50/1, cerca de 5× Sol e mais caro que Opus. Modelo indisponível não autoriza substituição mais cara: informe o impedimento e peça escolha ao dono.

Na tabela Claude atual, Opus custa 4/20/0,20; Sonnet 2/10/0,10; Haiku 0,10/0,50/0,01 até 100 mil tokens (acima: 0,50/2,50/0,05). Assim Sol e Terra custam metade das respectivas referências e Luna empata no contexto curto. Isso não garante metade do custo por issue: tokenizadores, raciocínio faturado, rodadas e cache diferem. Reavalie depois de cerca de 10 issues, por custo total, tempo e revisões. `session_cost.rb` mede Claude, não Codex.

Use Standard quando selecionável; não ative Fast/Ultrafast automaticamente. Na API, Sol/Terra acima de 272 mil tokens têm sobretaxa de contexto (2× entrada/cache, 1,5× saída); prefira nova etapa/sessão com handoff antes disso. É disciplina, não teto configurado. Não copiar `autoCompactWindow` do Claude. Uso da assinatura não tem essa sobretaxa de contexto. Franquia e créditos do plano não equivalem diretamente ao preço API: confira o [preço do Codex](https://learn.chatgpt.com/docs/pricing) antes de estimar gasto real.

## Execução, worktrees e permissões

- Confira Ruby, `gh` autenticado, git, hooks do projeto e acesso ao GitHub antes de claim. Não ler credenciais para testar autenticação. CLI `gh` é necessária aos scripts; o conector GitHub não a substitui.
- CLI sem ferramenta de worktree do aplicativo: use o caminho do playbook. No desktop, confira primeiro o caminho canônico `.agents/worktrees/{n}`. Quando a ferramenta ou a política de escrita exigir uma worktree gerenciada pelo aplicativo, reutilize ou crie uma com `list_artifacts`/`create_worktree`. Registre o caminho absoluto real e a razão da exceção no briefing e no log da issue para orientar os sensores e o fecho. Não crie outra worktree por trabalhador se ele vai apenas revisar.
- No fecho, siga `belt-human`; worktree gerenciada pelo aplicativo deve ser arquivada com `archive_worktree`, após conferir que está limpa, em vez de removida com git. Limpe a branch da demanda como no playbook. Confira de qual checkout a sessão depende antes de arquivar. Se o app recusar a operação, registre o caminho que ainda precisa de limpeza. Preserve a checkout principal do repositório e os portões de merge.
- `.claude/settings.json` não oferece proteção aqui. Preserve pre-push e portões de `belt.rb`/GitHub. Não afirme que uma proibição está tecnicamente bloqueada só por constar no prompt. Respeite sandbox e aprovação do Codex; não altere permissões globais para destravar a belt.
- Processo longo: `exec_command` retorna sessão; acompanhe com `write_stdin`. Leituras em lote, sem despejar logs grandes; finalize servidores da demanda antes do handoff, salvo a demonstração mantida pela sessão `belt-local` durante a revisão.

## Supervisão e execução agendada

Sem integração de eventos instalada, declare **sensores parciais**: painel, claims, log e LENTO funcionam; LOOP/ERROS/CHURN/PARADO/FORA DO CAMINHO não têm cobertura automática. Não há hook Codex instalado por este adaptador. Não simule eventos nem confunda falta de eventos com trabalhador parado. Use mensagens de progresso, conclusão e evidência no GitHub para supervisionar.

Se houver integração real, o contrato é o de `belt-panel`: normalize shell para `Bash` com `tool_input.command` e edições para `Edit`/`Write` com `tool_input.file_path` absoluto, pois o sensor reconhece esses nomes. Não envie segredos ou payloads brutos de autenticação. Para ligar o trabalhador à issue sem depender da worktree, o despacho manda o evento normalizado de `belt_panel.rb dispatch`. Worktrees fora de `.agents/worktrees` precisam de ajuste do sensor antes de habilitar detecção de caminho; até lá mantenha cobertura parcial declarada.

Ao pedido “toca sozinho”, descubra `automation_update` e siga seu schema. Não copie `/loop`, CronCreate nem o marcador `AGENT_LOOP_WAKE_belt`: são mecanismos de outras ferramentas. Agendamento deve retomar pelo GitHub com contexto novo, sem presumir que subagentes ou ids de ferramentas sobrevivem entre execuções. Se a cadência do playbook não for suportada, informe a limitação; não prometa continuidade. Sem agendador, rode só o ciclo atual. Notifique apenas mudança relevante, falha, conclusão ou decisão do dono; estado inalterado fica silencioso. “Para” cancela o agendamento. Merge continua sujeito à autorização canônica.
