# Intake

Feito pelo líder com o dono presente. A demanda fica na issue, não no git. Não implemente.

## Passos

1. **Entender.** Reformule o pedido numa frase (problema ou decisão). Falta decisão de produto → pergunte já, uma por vez, com opções e recomendação. Não adivinhe stack, host ou feature fora dos docs canônicos.
2. **Fatiar.** Uma issue = um assunto = uma PR revisável. Dois assuntos → duas issues; a segunda `--blocked-by` a primeira. Três ou mais fatias → programa (âncora `blocked` + filhas com `Programa: #n`).
3. **Classificar** cada fatia: tipo (`feature`|`bug`|`chore`|`docs`), prioridade (`p0` só quebra produção, segurança ou bloqueia a fila), faixa (`dominio`|`interface`|`plataforma`, ver PROCESS §5), dependências.
4. **Mostrar** a lista ao dono (título em inglês, tipo, prioridade, faixa, dependências) em uma tela. Crie depois do ok, ou direto se o dono disse "cria".
5. **Criar:** `ruby .agents/scripts/belt.rb create --title "…" --type … --priority … --lane … --intent "…" [--blocked-by N,N]`
6. **Spec já fechada na conversa** (aceite, fora de escopo, plano de teste, toca)? `edit-body` com a spec completa ([criteria/specify.md](../criteria/specify.md)), `log "## Spec …"`, `set-status ready`. Senão fica `inbox` para um construtor especificar.
7. Mostre `issue` e `url` de cada uma.

Pelo GitHub, o dono também pode usar o formulário "Demanda (esteira)": labels `belt` + `status:inbox` bastam para o `next`.
