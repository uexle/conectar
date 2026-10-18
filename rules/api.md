# API Postman

Ao acrescentar ou mudar um endpoint `/api` visível (nova interface JSON), actualizar **na mesma fatia**:

- [postman/conectar.postman_collection.json](../postman/conectar.postman_collection.json)
- variáveis novas em [postman/conectar.local.postman_environment.json](../postman/conectar.local.postman_environment.json)

Pastas = recurso (`Auth`, `Access`, `Account`, `Users`, `Projects`, `Groups`, `Roles`, `Records`). Um request por verbo+path. Só o que já existe na app — sem pasta vazia para o próximo PR.

Auth da coleção: Bearer `{{access_token}}`. `POST /api/tokens` sem auth; o teste grava `access_token`. Corpos `{ "data": { … } }` excepto tokens (`email`/`password` no root). Sem `PUT`. Host = `{slug}.conectar.localhost` (não o apex).

Contrato HTTP: [docs/product/behavior.md](../docs/product/behavior.md). Como documentar mudanças de contrato: [docs/guides/documentation.md](../docs/guides/documentation.md).
