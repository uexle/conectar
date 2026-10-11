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
  Pub --> Ok{"Aditivo?"}
  Ok -->|sim| Live["Tabela + UI + API"]
  Ok -->|não| Rej["Rejeitar"]
```

Modelo com dono: o registro recebe o `Organizations::User` atual na criação. Sem `scope=all`, lista/show/relação só vêem os próprios. Auxiliares N:N herdam a flag.
