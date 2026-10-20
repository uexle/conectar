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

Modelo com dono: o registro recebe o `Organizations::User` atual na criação. Sem `scope=all`, lista/show/relação só vêem os próprios. Auxiliares N:N herdam a flag.
