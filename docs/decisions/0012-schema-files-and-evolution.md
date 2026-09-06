# 0012. Schema do usuário, arquivos e evolução

- Status: aceita
- Data: 2026-09-05

## Contexto

O produto deixa o tenant definir modelos. Isso precisa de regras estáveis para tipos, relações, mudança no tempo e arquivos — sem virar um construtor SQL genérico.

## Decisão

### Identifiers

Projeto e modelo na URL usam `identifier` (string), único no escopo certo (projeto único no tenant; modelo único no projeto). O id numérico do banco não aparece na URL pública.

### Tipos de atributo (v1)

Primitivos persistidos em coluna SQLite: texto, inteiro, decimal, booleano, data, data/hora, enumeração.

**Arquivo** é tipo da plataforma, não BLOB no SQLite: Active Storage guarda o objeto; a tabela do modelo guarda a associação/referência. UI: upload. API: JSON com filename, content type e conteúdo **base64** (ou fluxo equivalente documentado na task). Leitura: metadados + URL, não o arquivo dentro do banco.

### Relações

v1: N:1 (FK no modelo filho) e o 1:N inverso na leitura/UI. O catálogo registra o *tipo* da relação. N:N fica para depois (tabela de junção), sem exigir migração destrutiva dos N:1 existentes.

### Evolução (v1)

Só operações não destrutivas:

- criar modelo novo
- adicionar atributo **opcional**
- adicionar relação N:1 nova

Proibido por enquanto: remover atributo ou modelo, renomear identifier, mudar tipo, tornar obrigatório um campo que já tem nulos. Publicar essas mudanças deve ser rejeitado.

### Extensões futuras (não construir agora)

- **Cobrança:** domínio à parte no plano de controle, organização = cliente. Records/Schema não chamam gateway.
- **Webhooks:** não haverá ([ADR 0015](./0015-no-outbound-webhooks.md)).
- **OpenAPI:** opcional, gerado do catálogo se for barato.

## Consequências

- Volume Docker inclui `storage/` de blobs.
- Dois projetos no mesmo tenant não compartilham o mesmo nome físico de tabela.

## Fontes

- [Active Record Migrations](https://guides.rubyonrails.org/active_record_migrations.html) (espírito aditivo)
- [Active Storage Overview](https://guides.rubyonrails.org/active_storage_overview.html)
- [Active Record Associations](https://guides.rubyonrails.org/association_basics.html)
