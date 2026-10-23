# 0006 — Publicação por operações e nulidade nativa no SQLite

Programa #158; fatia #159. Contrato observável: [behavior.md § Modelagem](../../product/behavior.md).

## Contexto

Publicar um modelo já publicado só sabia criar a tabela e acrescentar colunas opcionais. As capacidades seguintes (obrigatório depois de publicar, valor padrão, chaves compostas, enumeração) precisam de um mesmo esqueleto: comparar o que está **desejado** com o que está **aplicado**, listar o que falta como passos legíveis e aplicá-los sem deixar o modelo no ar pela metade. O SQLite (um arquivo por tenant) limita o `ALTER TABLE`: sem `ALTER COLUMN` até a 3.53, `ADD COLUMN` com `NOT NULL` exige default, `ADD COLUMN` não aceita `UNIQUE`.

## Decisão

- **Estado aplicado por atributo.** `organizations_model_attributes.applied_shape` (json) guarda o que ficou na tabela (`required`, `unique`, `cardinality`), gravado junto com `applied_at` (`ModelAttribute#mark_applied!`). Um atributo está pendente (`unpublished?`) se nunca foi aplicado **ou** o estado desejado difere do instantâneo. Uma linha com `applied_at` e sem instantâneo vale como em dia; a migration de `db/tenants_migrate` preenche as já aplicadas em todos os tenants.
- **Operações tipadas.** `Organizations::Model::Publication` compõe uma lista de operações (`CreateTable`, `AddColumn`, `AddOwnerColumn`, `PublishJunction`, uma classe por arquivo em `publication/`). Cada uma tem `preflight` (bloqueios `{ code:, count:, sample: }`), `description` (a linha da lista de pendências) e `apply!`. A publicação é válida se nenhuma operação bloqueia.
- **Pré-checagem dupla.** Corre no clique em Publish (a mensagem sai na tela e nada é enfileirado) e de novo dentro da transação do job (`apply!` levanta se houver bloqueio). O resultado do pedido é só UX: o job não confia nele.
- **Uma transação.** Todas as operações de uma publicação e a gravação de `applied_shape`/`applied_at` ficam numa só transação (o DDL do SQLite é transacional): uma falha na 2.ª operação desfaz a 1.ª. O modelo segue no ar (`live?`, decisão da #169); só o estado do último erro muda.
- **Nulidade: `ALTER COLUMN … SET/DROP NOT NULL` nativo (SQLite ≥ 3.53).** Medido no SQLite 3.54 do gem `sqlite3` 2.10: o comando muda a coluna no lugar, valida os dados (aborta com `constraint failed` se houver `NULL`, o que a pré-checagem deve contar antes) e **mantém** os índices únicos, a chave de `owned_by_id` e o `PRAGMA foreign_key_check` vazio. O `change_column_null` do Rails (reconstrói a tabela) obtém o mesmo resultado, mas **não é usado**: sem dado a proteger não há por que manter um segundo caminho; o teste de equivalência fica como registro. Um teste exige `SQLITE_VERSION >= 3.53`, para um downgrade do gem falhar alto. Esta decisão não expõe nenhuma operação de nulidade ainda: fica para as fatias que a usam (#161, #163).

- **Afrouxar (#161).** `DropNotNull` usa só o `ALTER COLUMN … DROP NOT NULL` nativo e `DropUniqueIndex` larga só o índice único de **uma** coluna (índices compostos e a FK ficam). `Publication` deriva as operações do instantâneo (`applied_shape`) contra o desejado; apertar é recusado na validação do atributo. O que a aplicação lê (`Entry`, API, descoberta) vem de `applied_required?`/`applied_unique?`/`applied_cardinality`, não do desejado: o contrato muda na publicação.

- **Chave única composta (#160).** `ModelUniqueKey` (+ `ModelUniqueKeyMember`, por id de atributo, com posição) segue o ciclo do atributo: `applied_at` quando o índice existe e `removal_requested_at` quando a remoção foi pedida e falta largar o índice. `CreateUniqueKey` confere os grupos repetidos (`GROUP BY … HAVING COUNT(*) > 1`, só linhas sem membro `NULL`) e cria o índice `unique_key_{id}`; `DropUniqueKey` larga o índice e apaga a chave. Cada operação marca a chave na mesma transação. As operações de remoção correm antes das de coluna, as de criação depois delas.

- **Apertar o obrigatório (#163).** `RequireAttribute` (existente) conta os vazios, preenche com o `backfill_value` do atributo quando há e aplica o `ALTER COLUMN … SET NOT NULL` nativo; `AddColumn` com obrigatório nasce `NOT NULL DEFAULT valor` (tabela com registros) ou opcional + `SET NOT NULL` (tabela vazia; o SQLite recusa `ADD COLUMN NOT NULL` sem default mesmo vazia); `AddFile` só confere a tabela vazia, porque anexo não é coluna. Os anexos moram no banco do plano de controle, então a contagem de vazios de um arquivo são duas consultas, não um join. O preenchimento é um dado do pedido: `mark_applied!` o zera.

- **Apertar a unicidade (#164).** `CreateUniqueIndex` agrupa os valores repetidos pela coluna (ActiveRecord, `Entry.for`), bloqueia com grupos, registros afetados e até 10 exemplos, e no `apply!` grava NULL no lugar de `''` (texto e enumeração) antes de criar o índice, na mesma transação: validação da aplicação e índice têm de concordar sobre o que é “em branco”. Vale também para N:1 → 1:1 (índice único da FK).

## Consequências

- Uma operação nova nasce como classe em `publication/` e entra em `Publication#build_operations`; não se acrescenta lógica de tabela dentro de `Publication`.
- Uma operação que reescreve a tabela corre na transação, com o `preflight` **dentro** dela. Não se desliga `foreign_keys` nem se recria a tabela à mão enquanto o caminho nativo existir.
- O instantâneo é a fonte do que está na tabela: quem muda o estado desejado de um atributo aplicado (fatias seguintes) também decide o que entra em `applied_shape`; nunca se grava `applied_at` sem ele, a não ser por `update_columns` de teste.
- `Entry.for` guarda uma classe imutável por (tenant, modelo, `catalog_version`) e só a mais recente de cada modelo. A publicação aplicada, e o que o catálogo lê sem publicar (nome, valores de enumeração, padrão), sobe `catalog_version` em todos os modelos do tenant na mesma transação; a classe antiga segue com quem já a lê. As operações da publicação leem por `Entry.fresh_for` (sem cache), porque rodam numa transação que pode desfazer-se.

## Alternativas rejeitadas

- Derivar o estado aplicado do próprio esquema do SQLite (`PRAGMA table_info`) em vez de um instantâneo: não distingue `unique` por índice de `unique` por restrição da relação 1:1, e custa uma leitura de esquema por atributo a cada render do editor.
- Reconstruir sempre a tabela (`change_column_null` do Rails): funciona, mas copia a tabela inteira e exige cuidar das chaves; o nativo faz a mesma coisa sem isso.
