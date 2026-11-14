# 0007 — Configurações: um mecanismo central, uma classe por persistência

Programa #205 (revisão da plataforma, achado A8); ADR da fatia #214, implementação no R4. Contrato observável de hoje: [behavior.md § Settings](../../product/behavior.md).

## Contexto

`Access::Setting` é **uma** linha com dois booleanos (`jwt_enabled`, `basic_enabled`), protegida por `single_row` e semeada por `ensure!`. Serve a `/settings` do tenant e a `/api/access`. Cada configuração nova nessa forma custaria uma coluna, uma migration em **todos** os SQLite de tenant e um caminho de auditoria próprio. O que vem aí precisa de várias: cadastro por método, [Google no tenant](./0011-google-no-tenant.md), e as settings do admin (checkpoint 11), que não têm tabela. O admin não abre o SQLite do tenant ([ADR 0004](./0004-registro-de-emails-enviados.md), [0005](./0005-trilha-de-auditoria.md)), então o mecanismo tem de funcionar nas duas persistências.

Configuração aqui é parametrização **de dentro** de uma organização ou da plataforma. Não é preferência de pessoa e não liga uma organização a outra.

## Decisão

- **Um mecanismo, escrito uma vez; cada persistência só declara os parâmetros dela.** O comportamento comum (linhas por chave, tipo, padrão, validação, leitura por pedido, auditoria) vive num concern `Settings::Store`, no padrão de `Audit::Trail` ([ADR 0005](./0005-trilha-de-auditoria.md)): o model que o inclui não repete lógica, só diz **quais secções e parâmetros importam para ele**. Há duas classes: `Organizations::Setting` (SQLite do tenant) e `Platform::Setting` (plano de controle). Uma não conhece a outra: o admin não vê parâmetro de tenant, o tenant não vê o da plataforma, **nada é herdado** entre elas (um valor da plataforma não vira padrão de um tenant) e nenhuma configuração se relaciona com a de outro tenant.
- **Configuração não é preferência de pessoa.** Idioma e tema são atributos do próprio usuário (já são colunas, como `appearance` em `Platform::User`) e ficam fora deste mecanismo. Não há escopo "pessoa" nem gancho para ele.
- **Um registro por classe, organizado em secções.** A classe declara tudo o que é dela num só lugar, por **secção** (`access`, `authentication`, `branding`…), que é também o card de `/settings` e a unidade da validação que cruza chaves. Em forma, não em código final:

  ```ruby
  class Organizations::Setting < Tenancy::Record
    include Settings::Store

    section :access do
      boolean :jwt_enabled, default: true
      boolean :basic_enabled, default: true
      validate_section { errors.add(:base, :all_disabled) unless jwt_enabled || basic_enabled }
    end
  end
  ```

  Cada parâmetro declara `type` (`boolean`, `integer`, `string`, `enum`), `default` e validação própria. A definição converte e valida; um parâmetro que a classe não declarou não grava; linha de um parâmetro que saiu do registro é ignorada na leitura. Um registro **global** com `scope:` por chave, ou uma classe por setting, ficam de fora (ver Alternativas).
- **Linhas tipadas por chave, não colunas numa linha.** Uma tabela por persistência (`organizations_settings`, `platform_settings`), uma linha por parâmetro configurado: `key` única (`secção.nome`, como `access.jwt_enabled`), `value` em JSON, `created_at`/`updated_at`. O tipo **não** é guardado: vem do registro. Parâmetro novo não pede migration nem toca os tenants que já existem.
- **O padrão mora no registro, não no banco.** Chave sem linha vale o padrão; a linha nasce na primeira escrita e **não é apagada** ao voltar ao padrão, porque "a organização escolheu" é diferente de "ninguém mexeu" quando o padrão mudar. O seed do tenant deixa de chamar `ensure!` e o tenant nasce sem linhas: o "os dois esquemas ligados ao criar" vira o `default: true` das duas chaves.
- **Leitura por pedido, sem cache entre pedidos.** A primeira leitura da classe carrega **todas** as suas linhas numa consulta e guarda no `Current`, **por tenant ativo** no caso de `Organizations::Setting` (um job que percorre tenants não reaproveita o de outro); o fim do pedido ou do job a descarta e uma escrita a invalida. Fica de fora `Rails.cache`: invalidar entre processos e entre tenants é fonte de bug que uma consulta por pedido não justifica. Quem hoje faz `Access::Setting.current` (a autenticação da API, o download de anexo, `/settings`) passa a ler o parâmetro pelo registro.
- **Configuração não aparece na API.** `GET`/`PATCH /api/access` **deixam de existir**, rota, controller e pasta do Postman: ligar e desligar JWT/Basic é uma decisão de quem administra a organização, na tela `/settings`, e não de um cliente que pode se trancar para fora desligando o esquema que usa. A API continua **lendo** os parâmetros (para saber se aceita JWT ou Basic), nunca os expõe nem os edita. Isto é uma quebra de contrato deliberada e anunciada aqui; o R4 a executa e atualiza `behavior.md`.
- **Quem edita: o recurso `settings`, nos dois catálogos, com `read` e `update`.** Sem `create`/`delete`: os parâmetros são declarados em código. Vale para **todas** as secções, inclusive `access`: o card aparece com `settings:read` e salva com `settings:update`. O recurso `api` fica só como a porta da API (`POST /api/tokens` e os registros exigem `api:read`) e perde as ações de escrita, que só serviam ao `PATCH /api/access`. O editor de papéis oferece só `read` e `update` para `settings` (como oferece só `read` para `emails` e `audit`), e `settings` entra nos recursos de tenant inteiro (`tenant_wide_resources`). Permissão por secção fica fora até alguém precisar.
- **Auditoria por chave, como qualquer linha** ([ADR 0005](./0005-trilha-de-auditoria.md)). A linha é `audited trail: …` na trilha da classe (`Organizations::AuditEvent`, `Platform::AuditEvent`), categoria `setting` (`created` na primeira escrita, `updated` depois), `auditable_label` com o rótulo do parâmetro (i18n) e diff `value: [antes, depois]`. Um formulário que muda dois parâmetros grava **dois** eventos: ao contrário de um `replace_*`, as chaves são independentes e o filtro por chave é o ponto. Segredo não é setting: chave, token e senha vivem em credentials ou variável de ambiente. O filtro do ADR 0005 age pelo **nome do campo** e o diff aqui se chama `value`, então ele não protegeria um segredo guardado como parâmetro: por isso nenhum entra.
- **Migração de `Access::Setting` (R4), em duas etapas.** (1) Uma migration de `db/tenants_migrate` cria `organizations_settings`, copia a linha de `access_settings` para `access.jwt_enabled` e `access.basic_enabled` (valores **escolhidos**, não padrão) e dá `settings:read`/`settings:update` aos papéis do tenant que têm `api:read`, `api:update` ou `api:manage` (o editor de papéis grava `manage` quando as quatro ações estão marcadas): `api:read` dá `settings:read`; `api:update` e `api:manage` dão `read` e `update`; mesmo `project` e `scope`. Papéis com o curinga `*` (o `owner`) já cobrem `settings` e não precisam de linha. Uma migration do plano de controle cria `platform_settings` e dá `settings` ao papel de `admins`, como foi feito com `emails` e `audit`. (2) Só depois de nenhum código ler `access_settings`, outra migration larga a tabela e deixa em `api` só `read`: `api:update`, `api:create` e `api:delete` soltos são apagados e `api:manage` **vira `api:read`** (sem duplicar um `read` que já exista), nunca é apagado, porque apagá-lo tiraria também a leitura da API. As duas etapas vão na mesma PR e no mesmo deploy (decisão do dono, 2026-10-23): não há rollback de deploy entre elas. Os `down` desfazem o esquema e copiam os valores de volta para `access_settings` (dev e teste), mas não devolvem as ações de `api` apagadas; produção não tinha dado que não pudesse ser refeito (2026-10-24). Os eventos `setting.updated` antigos, que apontam para `Access::Setting`, ficam como estão (o rótulo foi copiado, ADR 0005).

## Consequências

- Um agente não deve acrescentar coluna a `organizations_settings`/`platform_settings`, gravar o padrão como linha, apagar a linha ao voltar ao padrão, nem mover um padrão para o banco: o registro é a fonte do tipo e do padrão.
- Não deve recriar `/api/access` nem outro endpoint de configuração, expor um valor de setting na API, cachear em `Rails.cache` ou constante, ler configuração de tenant no admin, nem criar um tenant sem esperar que a leitura funcione sem linhas.
- Não deve pôr preferência de pessoa (idioma, tema) aqui, nem ler um parâmetro da plataforma como padrão de um tenant.
- `value` não é livre: só a definição escreve nele. Um `update_columns` ou SQL solto fura a validação e a auditoria.
- Remover um parâmetro do registro não apaga a linha; limpar linhas órfãs é uma migration deliberada, não um efeito colateral.
- Antes do R4 a falta de linha em `access_settings` respondia `render_unavailable` na API; com o padrão no registro vale `true`/`true`. A frase de `behavior.md` § Settings ("cada secção com a própria permissão") cai no R4, junto com esta decisão.
- Permissão por secção é uma decisão separada: se a secção `authentication` precisar de um editor próprio, é um ADR novo, não um `if` na tela.
- Os testes do R4 devem cobrir: tenant sem linhas lê o padrão; a migração preserva os dois valores e as permissões; `/api/access` não existe mais (404); um papel com `api:update` e outro com `api:manage` mantêm o salvar de `/settings` depois da migração, e o `manage` não perde `api:read` na etapa 2; um papel sem nenhum dos dois não salva (403); o admin não enxerga parâmetro de tenant e vice-versa; um parâmetro que muda grava um evento por chave.

## Alternativas rejeitadas

- **Um registro global com `scope:` em cada chave.** Seria uma lista só, mas obriga a validar "chave de outro escopo" em tempo de execução e mistura numa mesma lista o que o tenant e o admin nunca veem juntos. A classe por persistência dá o escopo de graça e o concern evita repetir o mecanismo.
- **Uma classe (ou registro) por setting.** Espalha a lista de parâmetros, não tem onde pôr a validação que cruza chaves nem o card da tela, e multiplica arquivos sem ganho: a secção já é a unidade de agrupamento.
- **Colunas numa linha única** (o que há): uma migration em todos os tenants por parâmetro, sem tipo nem padrão declarados, sem caminho para o plano de controle.
- **Uma coluna de valor por tipo** (`value_boolean`, `value_integer`…): mais esquema sem consulta que o peça; o tipo já está no registro.
- **Gems de settings** (`rails-settings-cached` e semelhantes): assumem armazenamento global e cache de processo, o que quebra com SQLite por tenant e com o plano de controle separado.
- **`Rails.application.credentials`/`config_for`**: estático por deploy, não editável pela organização nem pelo staff em tempo de execução.
- **Manter `GET`/`PATCH /api/access`**: preservaria o contrato, mas põe a decisão de autenticação nas mãos de quem autentica por ela e cria uma segunda porta para cada parâmetro novo.
- **Manter `api:update` para a secção `access`**: duas permissões para a mesma tela. O dono decidiu (2026-10-21) que todas as secções usam `settings`.
