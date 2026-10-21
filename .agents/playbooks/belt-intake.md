# Intake

Feito pelo líder com o dono presente. A demanda fica na issue, não no git. Não implemente.

## Passos

1. **Entender.** Reformule o pedido numa frase (problema ou decisão). Falta decisão de produto → pergunte já, uma por vez, com opções e recomendação. Não adivinhe stack, host ou feature fora dos docs canônicos.
2. **Encaixar** no [roadmap](../../docs/product/roadmap.md) (onda corrente, decisões do dono, lista "fora") e nas issues abertas (`gh issue list --label belt --search …`):
   - cabe na onda corrente → fatia do programa (`Programa: #n` no corpo, linha na âncora);
   - é de uma onda futura → linha na tabela daquela onda, sem issue;
   - está na lista "fora" ou contradiz uma decisão com data → pergunta ao dono antes;
   - já existe issue → não cria outra.
   Abrindo uma onda: as seções das etapas em [references/revision](../references/revision/) vão, em trecho com link, para o Contexto de cada fatia.
3. **Fatiar.** Uma issue = um assunto = uma PR revisável. Dois assuntos → duas issues; a segunda `--blocked-by` a primeira. Três ou mais fatias → programa (âncora `blocked` + filhas com `Programa: #n`).
4. **Classificar** cada fatia: tipo (`feature`|`bug`|`chore`|`docs`), prioridade (`p0` só quebra produção, segurança ou bloqueia a fila), faixa (`dominio`|`interface`|`plataforma`, ver PROCESS §5), dependências.
5. **Mostrar** a lista ao dono (título em inglês, tipo, prioridade, faixa, dependências) em uma tela. Crie depois do ok, ou direto se o dono disse "cria".
6. **Criar:** `ruby .agents/scripts/belt.rb create --title "…" --type … --priority … --lane … --intent "…" [--blocked-by N,N]`
7. **Spec já fechada na conversa** (aceite, fora de escopo, plano de teste, toca)? `edit-body` com a spec completa ([criteria/specify.md](../criteria/specify.md)), `log "## Spec …"`, `set-status ready`. Senão fica `inbox` para um construtor especificar.
8. Mostre `issue` e `url` de cada uma.

Pelo GitHub, o dono também pode usar o formulário "Demanda (esteira)": labels `belt` + `status:inbox` bastam para o `next`.
