# Intake

Feito pelo líder com o dono presente. A demanda fica na issue, não no git. Não implemente.

## Base atual antes de alterar a fila

1. `git fetch origin develop` e `git rev-parse origin/develop`: registre o SHA na âncora ou issue. Se o fetch falhar, confira a versão de `develop` via GitHub; sem confirmar a base atual, não abra nem repriorize demandas.
2. Leia o roadmap dessa revisão (`git show origin/develop:docs/product/roadmap.md`), começando pelo mapa de leitura. Compare com a checkout (`git diff HEAD origin/develop -- docs/product/roadmap.md`) e consulte a PR que mudou o plano quando houver divergência. CI remoto verde não comprova que a documentação local está atualizada. Não faça pull/reset sobre o trabalho do dono; para edições, use branch/worktree da base conferida.
3. Confira issues abertas e programas anteriores. Roadmap determina **prioridade e versão**; contratos vigentes ficam nos docs de domínio. Relatórios históricos e issues fechadas não autorizam recuperar a ordem antiga.
4. Se o dono pediu só abertura ou correção, termine após verificar as issues: não faça `next`, claim, despacho ou agendamento.

## Passos

1. **Entender.** Reformule o pedido numa frase (problema ou decisão). Falta decisão de produto → pergunte já, uma por vez, com opções e recomendação. Não adivinhe stack, host ou feature fora dos docs canônicos.
2. **Encaixar** no [roadmap](../../docs/product/roadmap.md) (onda corrente, decisões do dono, lista "fora") e nas issues abertas (`gh issue list --label belt --search …`):
   - cabe na onda corrente → fatia do programa (`Programa: #n` no corpo, linha na âncora);
   - é de uma onda futura → linha na tabela daquela onda, sem issue;
   - está na lista "fora" ou contradiz uma decisão com data → pergunta ao dono antes;
   - já existe issue → não cria outra.
   Abrindo uma onda: use a lista de abertura do roadmap, quando houver. Consulte só as seções pertinentes de [references/revision](../references/revision/) e leve um trecho com link como justificativa histórica, sem copiar sua numeração de ondas. Fatias cuja spec depende do resultado de outra ficam “a criar” na âncora até a dependência concluir.
3. **Fatiar.** Uma issue = um assunto = uma PR revisável. Dois assuntos → duas issues; a segunda `--blocked-by` a primeira. Três ou mais fatias → programa (âncora `blocked` + filhas com `Programa: #n`).
4. **Classificar** cada fatia: tipo (`feature`|`bug`|`chore`|`docs`), prioridade (`p0` só quebra produção, segurança ou bloqueia a fila), faixa (`dominio`|`interface`|`plataforma`, ver PROCESS §5), dependências.
5. **Mostrar** a lista ao dono (título em inglês, tipo, prioridade, faixa, dependências) em uma tela. Crie depois do ok, ou direto se o dono disse "cria".
6. **Criar:** `ruby .agents/scripts/belt.rb create --title "…" --type … --priority … --lane … --intent "…" [--blocked-by N,N]`
7. **Spec já fechada na conversa** (aceite, fora de escopo, plano de teste, toca)? `edit-body` com a spec completa ([criteria/specify.md](../criteria/specify.md)), `log "## Spec …"`, `set-status ready`. Senão fica `inbox` para um especificador.
8. Mostre `issue` e `url` de cada uma.

Pelo GitHub, o dono também pode usar o formulário "Demanda (esteira)": labels `belt` + `status:inbox` bastam para o `next`.
