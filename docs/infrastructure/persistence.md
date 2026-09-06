# Persistência

## Bancos

| Papel | Tecnologia | Tenanted |
| --- | --- | --- |
| Plano de controle | SQLite (schema próprio: PlatformUser, orgs, billing futuro) | não |
| Dados de cada organização | SQLite (schema próprio: TenantUser, projetos, catálogo, registros) | sim |
| Solid Queue / Cache / Cable | SQLite | não (app) |

WAL e o tuning de produção que o Rails 8 gera devem permanecer.

## Arquivos

Active Storage em disco, no mesmo volume que os SQLite. O banco só guarda a referência.

## Volume

`storage/` fora da imagem Docker. Sem isso, cada deploy apaga tenants, o plano de controle e os blobs.

## Backup

- Snapshot do volume.
- Unidade lógica de restore de cliente = arquivo SQLite do tenant + blobs daquele tenant.
- Restore de tenant não reescreve PlatformUsers nem o registry.
- Restore do plano de controle não reescreve TenantUsers nem senhas do produto.

## Limites

Um arquivo por organização escala em número de clientes e em carga moderada por cliente. Não é analytics pesado nem vários hosts web compartilhando o mesmo SQLite.
