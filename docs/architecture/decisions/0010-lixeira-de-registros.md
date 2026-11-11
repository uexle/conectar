# 0010 — Lixeira de registros e Desfazer

Programa #297; decisão na #299, código na #300. Contrato observável: [behavior.md § CRUD web](../../product/behavior.md) e § API.

## Contexto

Apagar um registro de modelo publicado hoje é `destroy` físico, na web (com confirmação) e na API. A identidade ([style.md § Ações e escrita](../../reference/style.md)) pede o contrário: apagar registro é **imediato, com toast "Desfazer"**; confirmação só para apagar estrutura (campo, tabela). Desfazer exige que o registro continue existindo depois do clique, ou seja, uma lixeira. Restrições: as tabelas dos modelos são dinâmicas e só mudam por operação de publicação ([ADR 0006](./0006-publicacao-por-operacoes.md)); o índice único do SQLite não tem condição por linha que a aplicação mantenha em dia com o catálogo; e hoje um registro apontado por relação N:1/1:1 aplicada não se apaga (`restrict_dependent`), o que inclui o registro com vínculo N:N, porque o auxiliar aponta para os dois lados por N:1.

## Decisão

- **Marca na própria tabela.** Cada tabela de modelo publicado, auxiliares N:N inclusive, ganha uma coluna `discarded_at` (data/hora, opcional, com índice), como `owned_by_id`: nasce em `CreateTable` e chega às tabelas já no ar por uma operação tipada de publicação (uma classe em `publication/`), sem passar pelo catálogo de atributos. Apagar grava a hora; Desfazer grava `NULL`; nada é copiado.
- **O apagado não aparece.** A classe do registro (`Entry.for`) lê por padrão só as linhas sem marca: lista, ficha e painel, `GET` da API, escolhas e listas de relação, abas de relação, contagens e ⌘K. Ficha ou `?record=` de um registro na lixeira responde como inexistente.
- **A unicidade conta a lixeira.** O índice único (simples, composto, o par único do N:N ou o da FK de uma relação 1:1) continua cobrindo a linha apagada, e a validação da aplicação também, para as duas concordarem como na #164: criar um igual enquanto o outro está na lixeira dá o mesmo `:taken` de hoje (422 no formulário, 409 na API). Como ninguém ocupa o lugar do apagado, **restaurar nunca colide**. Na 1:1, o seletor da relação também conta o registro na lixeira que já aponta para um alvo: esse alvo não é oferecido, porque o save o recusaria com `:taken`.
- **Referências: a recusa fica.** Um registro apontado por N:1/1:1 aplicada, ou com vínculo N:N, continua sem poder ser apagado (`restrict_dependent`); nada vai à lixeira. Assim nenhum registro visível aponta para um apagado. Quem aponta e já está na lixeira **não** segura o alvo (apagar o filho e depois o pai é o caminho natural). Em troca, restaurar um registro cujo alvo de relação está na lixeira (ou já purgado) é recusado com erro em `base`. Como o filho foi para a lixeira antes do pai, a purga o leva antes, e a referência nunca fica pendurada.
- **Desligar não é apagar.** Tirar um vínculo N:N no seletor da relação continua removendo a linha do auxiliar em definitivo: é edição do registro dono, que se desfaz editando de novo. Apagar uma linha do auxiliar pela lista dele (auxiliar com atributos extra) vai à lixeira como qualquer registro.
- **Desfazer.** O toast do delete (`Ui::Toast`, ação "Desfazer" num `button_to`, 8 s) restaura. Restaurar pede a **mesma autorização do delete**: permissão `delete` no recurso do modelo, com o mesmo escopo `own`/`all`, avaliada de novo no pedido (não basta ter apagado). Não há tela de lixeira nesta onda.
- **API.** `DELETE /api/...` manda à lixeira com o mesmo `204` de hoje, e o registro some do `GET` e das relações. Sem endpoint de restauração nesta onda.
- **Purga.** O registro fica **30 dias** na lixeira. Um job recorrente por tenant (`Organizations::`, entrada do `recurring.yml` com `with_each_tenant`, como em [rails.md § Jobs](../../reference/rails.md)) apaga em definitivo as linhas vencidas e só então solta os anexos (Active Storage, que moram no plano de controle). Até a purga, os anexos ficam, mas inacessíveis como o registro.
- **Sem auditoria.** Apagar, desfazer e purgar registro dinâmico seguem sem evento, como o resto do CRUD dinâmico ([ADR 0005](./0005-trilha-de-auditoria.md)).

## Consequências

- `behavior.md` § CRUD web troca "delete com confirmação" por "delete imediato, com toast Desfazer; vai à lixeira por 30 dias" na PR da #300, junto com o código; § API registra que `DELETE` não é mais físico. `style.md` não muda.
- Um agente não deve ler uma tabela de modelo sem o escopo da lixeira fora da classe do registro (o `unscoped` só na restauração, na purga e nas pré-checagens da publicação), nem tirar a linha apagada da conta da unicidade para "liberar" o valor.
- As pré-checagens da publicação (vazios, repetidos, chave composta) contam também as linhas da lixeira: elas estão na tabela e voltam com o Desfazer. As mudanças destrutivas previstas na [V2](../../product/roadmap.md#v2) (remover atributo, converter tipo, remover valor de enumeração) valem para elas também.
- O snapshot semanal (R4) copia o arquivo inteiro, lixeira inclusive; restaurá-lo devolve a lixeira daquele momento, e a purga segue a partir das datas gravadas.
- A purga apaga quem aponta antes do alvo quando os dois vencem na mesma rodada do job.
- Apagar em massa (#304) usa o mesmo caminho e o mesmo Desfazer.

## Alternativas rejeitadas

- **Tabela de lixeira separada** (copiar a linha para outra tabela e apagar a original): cada modelo teria uma segunda tabela a manter em dia com cada publicação, a cópia perde a chave e os anexos, e restaurar teria de reinserir a linha passando de novo pela unicidade e pelas relações. A coluna custa uma operação de publicação e um escopo.
- **Índice único só das linhas vivas** (índice parcial `WHERE discarded_at IS NULL`): libera o valor para um novo registro, mas aí a restauração pode colidir e o Desfazer falha sem que o usuário entenda por quê.
- **Mandar à lixeira também o registro referenciado**, com a relação mostrando "apagado": toda leitura de relação, escolha e serialização teria de tratar o alvo oculto. Recusado pelo dono (2026-10-27).
