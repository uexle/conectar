
# Intake

Entrada **manual**. A demanda fica na issue, não no git. Não implementes. Specify a fundo só se a pessoa pedir nesta mensagem.

## Passos

1. Tipo: `feature` | `bug` | `chore` | `docs`. `p0` só quebra produção / segurança / bloqueia a fila.
2. `ruby .agents/scripts/belt.rb create --title "{título}" --type {type} --priority {p} --intent "{uma frase}"`
3. Mostra `issue` e `url`. Para.

Humano também pode usar o template GitHub “Demanda (esteira)” — labels `belt` + `status:inbox` chegam para o `next`.
