# Modelagem e publicação

Fonte: [behavior.md](../../product/behavior.md). N:1 / 1:1 no modelo que guarda a FK. N:N gera um modelo auxiliar. API e CRUD só depois de publicar.

```mermaid
flowchart TD
  Draft["Rascunho: modelo + atributos"] --> Rel{"Tipo relação?"}
  Rel -->|N:1 / 1:1| FK["FK neste modelo; 1:1 também unique"]
  Rel -->|1:N dono da chave| Ban["Recusar — inverter e configurar no filho"]
  Rel -->|N:N| Aux["Modelo auxiliar: FKs para X e Y, atributos extra"]
  Rel -->|não| Col["Coluna: tipo, required, unique, arquivo"]
  FK --> Pub
  Aux --> Pub
  Col --> Pub["Publicar"]
  Pub --> Ops["Operações pendentes: desejado × aplicado"]
  Ops --> Ok{"Pré-checagem sem bloqueio?"}
  Ok -->|sim| Live["Uma transação: operações + estado aplicado → tabela + UI + API"]
  Ok -->|não| Rej["Publish desabilitado, motivo e contagem; 422 sem enfileirar"]
```

Publicar compara o estado desejado de cada atributo com o `applied_shape` e lista uma operação por diferença (criar a tabela, acrescentar coluna, coluna do dono, tabela de junção). O modelo já publicado segue no ar durante e depois de uma publicação que falha. Detalhe: [ADR 0006](../decisions/0006-publicacao-por-operacoes.md).

## Evolução de um modelo já publicado

Cada mudança é **afrouxar** (sempre permitido, nunca perde dado) ou **apertar** (só passa depois de uma pré-checagem dos dados). O que não perde dado nem muda a tabela é **metadado** e vale na hora, sem Publish.

```mermaid
flowchart TD
  Edit["Editor de um modelo publicado"] --> Kind{"O que muda?"}
  Kind -->|"metadado: nome, cor de enum, valor padrão"| Now["Vale na hora, sem Publish"]
  Kind -->|"afrouxar: obrigatório→opcional, único→não único, 1:1→N:1, valor novo de enum"| Loose["Operação DropNotNull / DropUniqueIndex; nenhum dado muda"]
  Kind -->|"apertar: opcional→obrigatório"| Req["RequireAttribute: conta vazios; preenche com o valor do pedido; SET NOT NULL"]
  Kind -->|"apertar: →único, N:1→1:1"| Uniq["CreateUniqueIndex: grupos repetidos; ''→NULL; índice"]
  Kind -->|"atributo novo obrigatório"| New["AddColumn: tabela vazia ou valor padrão; relação, arquivo, data/hora e único com registros: recusado"]
  Kind -->|"chave composta"| Key["CreateUniqueKey / DropUniqueKey: grupos repetidos; remover é pendência"]
  Loose --> Ops
  Req --> Ops
  Uniq --> Ops
  New --> Ops
  Key --> Ops["Lista de operações → Publish"]
  Ops --> Chk{"Pré-checagem sem bloqueio?"}
  Chk -->|sim| Tx["Uma transação (a pré-checagem refaz-se dentro dela); modelo segue no ar"]
  Chk -->|não| Blk["Bloqueio com contagem e exemplos; Publish desabilitado"]
```

Contrato: antes do Publish o formulário, a API e a descoberta seguem com o estado **aplicado** (`applied_required?`, `applied_unique?`). Fora destas operações (remover, renomear, converter tipo) a publicação continua recusando; o backlog está na âncora #158.

Modelo com dono: o registro recebe o `Organizations::User` atual na criação. Sem `scope=all`, lista/show/relação só vêem os próprios. Auxiliares N:N herdam a flag.
