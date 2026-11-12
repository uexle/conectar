# 0005 — Trilha de auditoria: registro próprio por persistência

Programa #145; núcleo e plano de controle na fatia #178. Contrato observável: [behavior.md § Auditoria](../../product/behavior.md).

## Contexto

Staff e owners precisam ver quem mudou um papel, grupo, usuário ou organização, e quando, dentro da plataforma. Há dois schemas (plano de controle e SQLite de cada tenant) e uma regra firme: o admin não abre o SQLite do tenant.

## Decisão

- **Registro próprio, sem gem.** Uma tabela de eventos **por persistência** (`Platform::AuditEvent` no plano de controle; a do tenant vive no SQLite do tenant) e um namespace `Audit::` sem tabela nem classe própria, como `Authorization::` (`Audit::Recorder` grava, `Audit::Auditable` é o concern dos models, `Audit::Trail` é o concern das linhas, que não repete o nome `AuditEvent` da classe que o inclui). `audited` e `paper_trail` ficam de fora: a primeira assume **uma** classe de auditoria global (e o `< 8.2` travaria o Rails), a segunda versiona para reverter, que não queremos; nenhuma cobre login, reset nem API.
- **Destino explícito: a trilha é uma classe.** `Audit::Recorder.record(trail:, …)` e `audited trail:` recebem a **classe** que inclui `Audit::Trail` (`Platform::AuditEvent`), como `has_many` recebe a classe: sem tabela de destinos nem string a resolver. Nada lê um tenant implícito. Evento de tenant mora no tenant, evento da plataforma no plano de controle. Cada trilha declara só o que é dela: `audit_catalog` (categoria ⇒ ações, que dá validação, filtro e rótulos), `.current_actor` (o `Current.…` da superfície) e, se tiver, colunas próprias passadas por `audit_extra`/`extra:` (`organization_id` no plano de controle). Auditar um model novo é assim: incluir `Audit::Auditable`, `audited trail: …`, registrar a categoria no catálogo da trilha e os rótulos no i18n (ver [rails.md § Auditar um model](../../reference/rails.md)).
- **Captura híbrida.** O concern `Audit::Auditable` registra create/update/destroy de **uma linha** por callback, e cada model escolhe os campos como na gem `audited`: `audited trail:, only: [...]`, `except: [...]` ou os dois (primeiro `only`, depois `except`; um update sem campo auditado não gera evento; nome de campo errado falha no primeiro uso); operações que apagam e recriam várias (`replace_permissions!`, `replace_members!`, `replace_roles!`) gravam **um** evento com o conjunto (`{added:, removed:}`). Auditar por linha faria um save virar 2N eventos.
- **Política de falha.** Mudança de dado grava na **mesma transação** (`strict: true`): se a auditoria falha, a mudança reverte. Evento de autenticação é best-effort (`strict: false`): falha vira `Rails.error.report` e nunca bloqueia login nem envio.
- **Só acréscimo.** `readonly?` depois de criar, sem `updated_at`, sem rota nem método público de editar ou apagar; só expira por idade (`purge_expired`, 365 dias). Ator e registro auditado (`auditable_type`/`auditable_id`/`auditable_label`, o nome que a gem `audited` usa) têm **rótulo copiado** do momento: o histórico sobrevive à exclusão de quem agiu e do registro.
- **Segredos nunca entram.** O diff e os metadados passam por um filtro próprio (`password*`, `*_digest`, `token`, `authorization`, `session_token`, `secret`…), que vira `[FILTERED]`. O e-mail **não** é filtrado de propósito: é a identidade que se audita (o filtro de log da aplicação o mascara; aqui seria perder o fato).
- **Origem do contexto.** `Current` carrega `source` (`web`/`api`/`job`/`system`) e `ip_address` (o concern `RequestContext` dos controllers os grava); um job audita como `job` e sem ator, nunca como a requisição que o enfileirou. O `request_id` é a exceção de propósito: o job leva o do pedido que o enfileirou (`LogContext::Job`), então um evento de job se liga às linhas de log da requisição.
- **Recurso `audit` próprio (só `read`)** nos dois catálogos, separado de `emails`. O admin vê só eventos da plataforma.

## Consequências

- Um agente não deve auditar o CRUD dos registros dinâmicos dos modelos publicados, gravar segredo no diff, auditar linhas filhas de um `replace_*`, nem ler o SQLite de um tenant para montar a tela do admin.
- A coluna do diff chama-se `diff`, não `changes`: `changes` é método do Active Record e sombrearia o rastreio de alterações.
- O catálogo é **por trilha** (`audit_catalog`) e valida a escrita: uma ação fora dele não grava. Um model novo sem categoria registrada falha no primeiro teste, em vez de gerar eventos que a listagem não sabe filtrar nem rotular.
- Auditoria não é log de aplicação: tags e erros de log servem a operação (ver [infra.md § Logs](../../guides/infra.md)).

## Revisão para a onda 6 — registros customizados

Decisão da #444. Até a implementação na onda 6, vale o contrato acima e o [comportamento vigente](../../product/behavior.md#auditoria). A revisão amplia a trilha existente para responder quem alterou um registro ou vínculo, quando e por qual superfície.

- **Cobertura automática.** Todo modelo publicado não auxiliar gera histórico, sem ativação por modelo nem preenchimento retroativo. Formulário web, edição na grade, API e lote gravam pela mesma regra nas operações que cada superfície oferece. Criação, edição efetiva, envio à lixeira e restauração geram um evento por registro afetado pela operação, com a origem, o ator e a correlação do pedido. Pedido recusado, alteração sem efeito e purga física da lixeira não geram evento de registro. O [ADR 0010](./0010-lixeira-de-registros.md) continua a reger a lixeira.
- **Associações.** Mudanças de vínculo aparecem no histórico dos registros participantes afetados. Em N:N, criar ou remover o vínculo, enviar a linha auxiliar à lixeira, restaurá-la ou editar seus atributos extras aparece nas duas pontas. Uma troca de alvo aparece no registro de origem e nas pontas anterior e nova afetadas. Se a mesma operação altera campos e vínculos de um registro, seu evento reúne essas mudanças. Auxiliares não têm trilha própria. Todos os eventos e as escritas correspondentes ficam na mesma transação do tenant, inclusive em lote. Se uma escrita ou um evento falhar, a operação inteira reverte.
- **Conteúdo e retenção.** Identificar o registro por IDs estáveis de projeto, modelo e registro. Guardar a ação, a data, o ator histórico e a origem na trilha append-only do tenant. O diff usa antes/depois para campos, estado anterior/posterior para lixeira e restauração, e conjuntos de vínculos adicionados/removidos com as alterações de atributos extras. Valores entram somente para campos explicitamente autorizados para auditoria. Para os demais, guardar apenas que o campo mudou. Segredos, valores sensíveis, conteúdo e URLs de anexos ficam fora de diffs, rótulos e metadados. Usar rótulo técnico derivado do identificador do registro, sem copiar valores livres do modelo. Aplicar a retenção de 365 dias da trilha, independente dos 30 dias da lixeira.
- **Leitura.** Autorizar a cada consulta no tenant do evento, com `audit:read` e `read` no projeto e modelo do registro. Com `all`, o histórico inclui registros na lixeira e purgados enquanto o projeto e o modelo continuarem autorizáveis. Com `own`, exigir que o registro esteja ativo e pertença ao leitor tanto no momento da consulta quanto no evento. Uma transferência revoga o acesso do antigo dono e só dá ao novo dono acesso a eventos ocorridos sob sua posse. Para detalhes de um vínculo, verificar também a leitura do outro participante. Fora desse recorte, ocultar seus identificadores, rótulos e valores do vínculo, preservando apenas a indicação de que houve alteração de associação. Aplicar o mesmo filtro antes de gerar resultados de busca, contagens ou metadados de paginação.

A trilha continua separada por persistência. O plano de controle segue sem consultar o SQLite do tenant. A implementação da onda 6 atualizará o contrato observável e cobrirá os cenários de reversão integral de lote, vínculos, transferência de dono, lixeira, purga e isolamento por tenant.

## Alternativas rejeitadas

- Espelhar no plano de controle os metadados dos tenants: decisão futura (D1 do #145), nunca atalho de query.
- `Rails.event` como barramento de persistência: o `emit` corre inline, uma escrita lenta ou falha no banco afetaria quem chamou.
- Hash chain / envio para sink externo: o SQLite no mesmo volume não é imutável contra quem tem o host; o passo real é enviar logs para fora, fora do escopo.
