# Modelagem e publicação

Fonte: [behavior.md](../../product/behavior.md). Relação só no modelo que guarda a FK. API e CRUD só depois de publicar.

```mermaid
flowchart TD
  Draft["Rascunho: modelo + atributos"] --> Rel{"Tipo relação?"}
  Rel -->|N:1 / 1:1| FK["FK neste modelo; 1:1 também unique"]
  Rel -->|1:N dono da chave| Ban["Recusar — inverter e configurar no filho"]
  Rel -->|N:N| Later["Gancho: modelo auxiliar, não no v1"]
  Rel -->|não| Col["Coluna: tipo, required, unique, arquivo"]
  FK --> Pub
  Col --> Pub["Publicar"]
  Pub --> Ok{"Aditivo?"}
  Ok -->|sim| Live["Tabela + UI + API"]
  Ok -->|não| Rej["Rejeitar"]
```

Modelo com dono: o registro recebe o `Organizations::User` atual na criação. Sem `scope=all`, lista/show/relação só vêem os próprios.
