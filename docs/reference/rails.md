# Ruby e Rails

Como escrever código neste repositório. Stack e glossário: [overview.md](../architecture/overview.md). Hosts e módulos: [hosts-and-modules.md](../architecture/hosts-and-modules.md). Comportamento e API: [behavior.md](../product/behavior.md). Marca e casca: [style.md](./style.md). Git, CI e Kamal: [infra.md](../guides/infra.md).

RuboCop omakase formata. Sem regras extras em `.rubocop.yml`. Sem `frozen_string_literal`. Aspas duplas (omakase). Na dúvida, o [guia Rails](https://guides.rubyonrails.org/) — não blog, não “service objects everywhere”.

O app **já existe**. Não seguir o `rails new` de um template genérico. Não copiar RSpec, Devise, FactoryBot, Redis ou GHCR “porque o exemplo usava”.

## Mapa de leitura

| Tarefa | Secções |
| --- | --- |
| O que não usar (Devise, RSpec, …) | § O que não entra no código |
| Estilo Ruby / conditionals | § Ruby |
| Controllers, Formable, Turbo | § Controllers (e afins no índice do ficheiro) |
| Models, Authorization, multi-DB | § Models / Authorization (conforme headings) |
| Auth, fluxos de credencial | § Controllers → Before actions e concerns |
| Onde colocar concern, job ou arquivo novo | § Organização de pastas → Onde colocar um concern novo |
| Jobs, mailers, Active Storage | secções correspondentes mais abaixo |
| Testes (só ponte) | § Testes → [testing.md](./testing.md) |

## Princípio

Código mais simples que resolve o problema. Custo de runtime baixo. Sem feature especulativa. Sem abstração para uso único. Sem teto rígido de linhas: extrair concern ou classe quando aparecer **segunda responsabilidade**. Três linhas parecidas valem mais que um framework interno. Gem só quando o problema não cabe em ~20 linhas de Ruby.

Uma classe ou módulo por arquivo. Nome CamelCase. Comentário só no “porquê” não óbvio — nunca no “o quê”. Código morto apaga; não comenta.

## O que não entra no código

| Em vez de | Aqui |
| --- | --- |
| Devise | concerns `Authentication` × duas tabelas: `Platform::User` e `Organizations::User` |
| `User` / `Current.user` único | duas identidades, dois schemas, cookie **host-only** |
| Pundit / CanCanCan | `Authorization::Checker` + catálogo no `Permission` de cada persistência |
| jbuilder | `render json:` + erro comum |
| Sidekiq / Redis | Solid Queue / Cache / Cable (Queue in-Puma) |
| RSpec / FactoryBot | Minitest + fixtures |
| Webpack / esbuild | Importmap + Propshaft |
| `whenever` | `config/recurring.yml` |
| `app/services/` por ação | modelo rico + fachada entre **módulos** |
| UUID como PK “porque a URL expõe id” | PK inteira; na URL, `identifier` de projeto/modelo |
| índice `algorithm: :concurrently` | SQLite; índice normal na mesma migration da coluna |

Sem Packwerk, engines, Action Mailbox/Text no v1. Sem HTML gerado no JavaScript.

## Ruby

### Conditionals

1–2 `return`/`next` no início se o resto é o caso feliz. Daí para baixo, `if/else` linear. Sem pilha de guards. Não atribuir dentro do `if`.

```ruby
# GOOD: um guard, depois o caso feliz
def publish
  return if published?

  transaction do
    update!(published_at: Time.current)
  end
end

# BAD: guards empilhados
def publish
  return unless persisted?
  return if draft?
  return if published_at.present?
  update!(published_at: Time.current)
end

# BAD
if user = Organizations::User.find_by(email: email)
end

# GOOD
user = Organizations::User.find_by(email: email)
return unless user
```

### Ordem no arquivo

Métodos de classe (`self.xxx`) primeiro, depois instância pública, depois `private`. Métodos private na ordem em que são chamados — o leitor segue de cima para baixo.

```ruby
class Invoice
  def self.open
    where(closed_at: nil)
  end

  def finalize
    charge_card
    send_receipt
  end

  private
  def charge_card
    # ...
  end

  def send_receipt
    ReceiptMailer.with(invoice: self).deliver_later
  end
end
```

### `private`

Não indentar os métodos sob `private`. Sem linha em branco entre `private` e o primeiro método. Exceção: módulo que só tem métodos private — `private` no topo, com linha em branco depois, e sem indentar.

### Endless methods

`def foo = ...` só em one-liner óbvio (`*_params`, `delegate` curto). Fora isso, `def`/`end`.

### Bang

`!` só em método que tem par sem bang (`save`/`save!`, `create`/`create!`, `update`/`update!`). Não colocar `!` só para “parecer destrutivo”. Ruby já tem métodos destrutivos sem bang (`push`, `delete`, `replace`).

### Blocos e enumerables

- `.each` quando não precisa do retorno. `.map` só quando o resultado é usado.
- Preferir `.find`, `.select`, `.reject`, `.any?`, `.all?`, `.none?` a loop na mão.
- `.find_each` para lotes de record.

```ruby
# BAD: map jogado fora
users.map { |u| u.notify }

# GOOD
users.each { |u| u.notify }

# BAD: loop
emails = []
users.each { |u| emails << u.email if u.active? }

# GOOD
emails = users.select(&:active?).map(&:email)
```

### Value objects

`Data.define(:a, :b)` (ou `Struct.new`) para holder imutável sem comportamento. Virar classe quando precisar de validação, default ou métodos.

## Controllers

Controllers preparam variáveis, chamam um método de modelo/domínio e respondem. Lógica de negócio no modelo. Form object só se o controller ficar opaco.

### REST

URLs já mapeadas em [behavior.md](../product/behavior.md) (`/login`, `/signup`, `/password`, `/dashboard`, `/groups`, `/roles`, `/api/tokens`, CRUD em `/{project_identifier}/…`). Não “corrigir” isso para um nested resource de tutorial.

Estado **novo** que ainda não está no mapa (publicar modelo, arquivar projeto): nested resource REST, não `member { post :publish }`.

```ruby
# BAD
resources :models do
  member { post :publish }
end

# GOOD
resources :models do
  resource :publication, only: [ :create ]
end
```

`GeneratedApi` é **um** controlador genérico. Sem arquivo Ruby por modelo do usuário. Sem cookie, sem layout. Status: [behavior.md](../product/behavior.md). `head :no_content` no DELETE 204.

### Thin controller

```ruby
# BAD
def create
  @org = Organization.new(organization_params)
  @org.created_by = Current.user
  if @org.save
    ProvisionTenantJob.perform_later(@org)
    redirect_to @org
  else
    render :new
  end
end

# GOOD
def create
  @organization = Platform::Organization.register(
    platform_user: current_platform_user,
    name: organization_params[:name],
    slug: organization_params[:slug]
  )
  if @organization.errors.empty? && @organization.requested?
    redirect_to organization_path
  else
    render :show, status: :unprocessable_entity
  end
end

private
def organization_params = params.expect(platform_organization: [ :name, :slug ])
```

### Strong params

HTML: `params.expect` (Rails 8). Levanta erro se o shape não bater; mais estrito que `permit`. Método private `<recurso>_params`.

API gerada: a lista vem do **schema publicado**, não de um permit estático eterno.

```ruby
# BAD
def update = @post.update(params[:post])

# GOOD
def update
  if @post.update(post_params)
    redirect_to @post
  else
    render :edit, status: :unprocessable_entity
  end
end

private
def post_params = params.expect(post: [ :title, :body, tag_ids: [] ])
```

### Before actions e concerns

`before_action` para carga, host e permissão. Compartilhar em `app/controllers/concerns/`. Preferir método de classe declarativo (`allow_unauthenticated_access only: :new`) a `skip_before_action` solto. `return if performed?` só depois de um método chamado **dentro** da action que pode renderizar: um `before_action` que renderiza já para a cadeia, e helper que levanta não precisa de guard.

Auth do gerador Rails: concern `Authentication` (fluxo do cookie) + overlay da superfície (`Platform::Authentication` no plano de controle — apex e `admin`; `Organizations::Authentication` no tenant). A superfície define `session_class`, `unauthenticated_url`, `authenticated_root_url` e o helper `current_*`. Sem `Current.user`. `allow_unauthenticated_access` por ação pública da **aquela** superfície.

Fluxos de credencial (login, cadastro, reset, código por e-mail, reautenticação, sessões): o concern faz o fluxo, a view é uma, e o controller de cada host só declara a classe de usuário, os paths e o que a tela mostra a mais (o texto continua no namespace da superfície). O que o fluxo partilha mora no namespace `Authentication::` ([onde colocar](#onde-colocar-um-concern-novo)). Regras que se repetem:

- **Ação nova de autenticação é recurso REST** (`resource :session_email_code`, `Reauthentication`), com nome de capacidade; nunca ação solta nem `if staff` espalhado. Capacidade por superfície é método sobrescrito no controller (`AccountSettings` é partilhado por portal, tenant e staff). Controllers de host levam `Tenant*` / `Staff*`; o portal fica sem prefixo.
- Constante sempre qualificada (`Authentication::SignIn`); dentro de `Platform::` ou `Organizations::` escreva `::Authentication`, porque os overlays têm o mesmo nome.
- Segredo de uso único (código, token) nunca é argumento de job: nasce dentro do `perform` ([ADR 0001](../architecture/decisions/0001-codigo-por-email.md)).
- Provedor externo: sem módulo nem concern com nome de provedor; o model da identidade mora no módulo dono da tabela; o middleware OmniAuth fica em initializer, só no apex e só com credentials ([ADR 0003](../architecture/decisions/0003-google-no-portal.md)).

Cadastro público, hoje, só no apex. Toast HTML: `FlashToast` no `ApplicationController` — `toast_notice!` / `toast_alert!` / `toast_warning!` (chave em `flash.*` ou mensagem/`full_messages`); atalhos de sucesso (`toast_created!` etc.). Sem `flash[:notice]=` / `redirect_to …, alert:` soltos na superfície HTML.

Apex e `admin` compartilham o overlay. Telas autenticadas do portal: `PortalController` (layout dashboard, `Permission`, `permission_user` = `current_platform_user`). Telas staff: `StaffController` com layout da casca e `admin?` em todo pedido. Login/logout staff ficam no overlay, sem essa autorização, para não vazar quem é staff. Sem módulo `Admin`. Telas do tenant: `TenantController` com a mesma casca (`layouts/tenant` → `_chrome`; Home, Projects, Groups, Roles, Settings, Account). Conta reutiliza `AccountSettings` e as views de `accounts/` contra `Organizations::User`. Parametrizações do produto: `/settings` no `{slug}` (padrão Account, um card por secção; primeira secção JWT/Basic). Settings do admin: `/settings` no `admin.*` (plano de controle; depois do CP8). Sem o staff abrir o SQLite do tenant. Ficha do projeto: `/projects/{id}`. Recurso de produto: `/{project_identifier}/…`. Transversal (`/`, `/projects`, `/users`, `/groups`, `/roles`, `/settings`, `/account`) sem identifier. A sidebar aceita um seletor de contexto entre lockup e busca (`layouts/_chrome_context`); no v1 só o tenant preenche a lista. Portal e admin omitem. O concern `Organizations::ProjectContext` só grava o cookie e expõe `current_project` / `accessible_projects`; a lista vem do Checker (`User#accessible_projects`). Autorização na URL do produto: identifier + `permitted_project?`.

`Current` é por superfície: sessão do plano de controle **ou** do tenant, nunca um `User` único. Helpers (`current_platform_user` / `current_tenant_user`) leem essa sessão. Não `Current.user.posts.find`.

API do tenant (`Api::BaseController` < `ActionController::API`): overlay `Api::Authentication` (JWT HS256 em `Access::Token` e/ou HTTP Basic). **Não** incluir o concern de cookie, `Localizable`, `TenantController` nem `allow_browser`. `Current.api_user` é o ator; `Current.session` fica `nil`. `Current.organizations_user` no `/api` é só `api_user`. Esquemas ligados em `Organizations::Setting[:access]` (`Settings::Store`, [ADR 0007](../architecture/decisions/0007-configuracoes.md)). Envelope `{ data }` / `{ error: { status, code, messages, fields? } }`.

### Respostas

- Sem corpo: `head :forbidden`, `head :no_content`.
- Form HTML que falhou: `render :new, status: :unprocessable_entity` (Turbo re-renderiza no lugar). Não `render :new` sem status.
- API: `render json:` + objeto de erro comum. Sem jbuilder.

## Models

Lógica no model e nos concerns do model, não no controller. Concern transversal em `app/models/concerns/`; específico do model em `app/models/<model>/` ([onde colocar](#onde-colocar-um-concern-novo)). Includes em ordem alfabética. Um concern, uma responsabilidade.

Corpo do model: includes → associações → callbacks → scopes → `delegate` → validações → métodos públicos → private.

```ruby
class Platform::User < ApplicationRecord
  has_secure_password
  generates_token_for :password_reset, expires_in: 15.minutes

  has_many :memberships, foreign_key: :platform_user_id, dependent: :destroy, inverse_of: :platform_user
  has_many :groups, through: :memberships

  attr_accessor :skip_default_group

  after_create :assign_default_group, unless: :skip_default_group

  normalizes :email, with: -> { _1.strip.downcase }

  validates :email, presence: true, uniqueness: true
end
```

### ActiveRecord moderno

- `has_secure_password` com `validations: false` onde o digest nulo é válido (behavior.md § Credencial). Todo `authenticate*` novo iguala o custo de bcrypt quando o digest é nulo.
- `normalizes :email, with: -> { _1.strip.downcase }`.
- `generates_token_for :password_reset, expires_in: 15.minutes` no reset **daquela** superfície.
- Sem `encrypts` para 2FA (fora do v1).
- Enum com `prefix: true` se o nome colidir:

```ruby
# BAD: enum status: { draft: 0, published: 1 }  → #draft? colide
# GOOD
enum :status, { draft: 0, published: 1 }, prefix: true
# Model.status_draft, record.status_published?
```

### Defaults, delegate, validações

- `belongs_to :creator, default: -> { current_tenant_user }` só quando o default for da **superfície certa**.
- `delegate :name, :email, to: :user, prefix: true` para não repetir getter.
- Validar o que o banco não garante: regra de negócio, formato, presence, uniqueness (com índice único). Validator próprio se a regra se repetir entre models.
- Restrição de forma de um atributo vale também para o rascunho quando a forma cria efeitos na gravação (auxiliar, pontas, inverso): `on: :create` sozinho deixa o `update` produzir um estado que a criação recusaria.

### Tipos de atributo

O que um tipo de atributo de catálogo significa mora em `Organizations::AttributeKind` (PORO): `AttributeKind.fetch(nome)` (string ou símbolo; desconhecido → `KeyError`) devolve o objeto do tipo; `AttributeKind.names` dá a ordem. Regras e a coluna `kind` seguem com o nome em string; quem precisa do comportamento chama `fetch`, nunca `case`/`when "<tipo>"` nem lista literal de tipos fora do registro.

- **Tipo novo:** classe em `app/models/organizations/attribute_kind/<tipo>.rb`, entrada na lista explícita de `attribute_kind.rb` (não `inherited` nem varrer a pasta: com `eager_load` desligado a subclasse sumiria), rótulo `tenant_models.kinds.<tipo>` nos dois locales, `test/models/organizations/attribute_kind/<tipo>_test.rb`.
- **Interface** (padrão na base; a subclasse sobrescreve só o que difere): `column_type`; `scalar?`, `accepts_default?`, `blank_string?` (`''` é vazio e entra na busca), `presence_checked?`; `literal_valid?(valor, enum_values:)` (padrão e preenchimento); `form_error(bruto, enum_values:)` → símbolo ou `nil`; `cast_json(valor, required:)` → valor ou símbolo de erro; `serialize(record, rule, url_options:)` → `{ chave => valor }`; `exact_match?`, `filter_values(enum_values:)`, `filter_label(valor)`; `empty_value?(valor)`, `format(valor)`; `input_field`, `input_options`; `numeric?`, `wraps?`, `catalog_labeled?`; `relation?`, `file?`, `enumeration?`.
- **Fronteira model/view:** o tipo não chama helper de view, `tag`, `link_to` nem `form.*` e não gera HTML (texto puro via `ActiveSupport::NumberHelper` e `I18n`). Os helpers perguntam ao tipo e desenham; ramificam só por `relation?`, `file?` e `enumeration?` (dados próprios: cardinalidade, anexo, valores e cores).
- **Constantes do core:** dentro de `Organizations::AttributeKind` e subclasses, `Integer`, `Date` e `File` são tipos do registro; o core vai com `::` (`::Integer`, `::Date`, `::Time`, `::File`, `::BigDecimal`).

## ActiveRecord e queries

### Associações

- `inverse_of` em associação bidirecional que você percorre nos dois sentidos (evita N+1 em memória).
- `touch: true` no `belongs_to` só se o cache key do pai tiver de invalidar.
- `counter_cache: true` só se a tela mostrar a contagem com frequência.
- `dependent: :destroy` / `:delete_all` / `:nullify` — escolher. Sem órfão.

```ruby
class Post < ApplicationRecord
  belongs_to :author, class_name: "Organizations::User", inverse_of: :posts
end

class Organizations::User < ApplicationRecord
  has_many :posts, inverse_of: :author, dependent: :destroy
end
```

### N+1

- `includes(:assoc)` quando toca a associação em cada record.
- `preload(:assoc)` quando não precisa dela no WHERE.
- `eager_load(:assoc)` quando precisa (LEFT OUTER JOIN). Em listas paginadas, limitar os registros no banco antes de carregar as associações; cumprir o teto de consultas carregando a coleção inteira e fatiando em memória não é aceitável.
- Development e test: `strict_loading` no modo `:n_plus_one_only`.

```ruby
# BAD
Post.recent.each { |p| puts p.author.name }

# GOOD
Post.recent.includes(:author).each { |p| puts p.author.name }
```

Query de negócio do tenant exige `current_tenant`. **Nunca** `Model.unscoped` em request web/API sem justificativa e teste. Isolamento é o arquivo SQLite + identifier + `Access`.

Registro de modelo publicado: a classe do `Entry.for` só lê o que não está na lixeira (escopo padrão em `discarded_at`). Ler a lixeira é `with_discarded` / `discarded`, só na restauração, na purga, na unicidade e nas pré-checagens da publicação ([ADR 0010](../architecture/decisions/0010-lixeira-de-registros.md)); apagar é `discard`, não `destroy` (que fica para a purga e o desligar do N:N).

### Idiomas de query

```ruby
@user.posts.present?              # carrega tudo
@user.posts.exists?               # SELECT 1 LIMIT 1

User.left_joins(:sub).where(subscriptions: { id: nil })
User.where.missing(:subscription)

User.active.map(&:email)          # objetos AR inteiros
User.active.pluck(:email)         # Array<String>

relation.size                     # se já carregou
relation.count                    # SELECT COUNT(*)
```

- `.find_each` em lote (default 1_000).
- `insert_all` / `upsert_all` / `update_all` pulam callbacks e validações — só quando esse trade-off for consciente.

### Scopes

Sempre devolvem relation (encadeiam). Nome por intenção: `recent`, não `ordered_by_created_at_desc`. Agrupar: ordenação → estado → preload → parametrizado.

```ruby
scope :recent, -> { order(created_at: :desc, id: :desc) }
scope :open,   -> { where.missing(:closure) }
scope :with_authors, -> { preload(:author) }
scope :sorted_by, ->(attribute) {
  case attribute.to_s
  when "recent"  then recent
  when "popular" then order(votes_count: :desc)
  else recent
  end
}
```

### Transactions

Writes relacionados: `transaction do ... end`. Não enfileirar job nem chamar HTTP de dentro da transaction.

## Callbacks e jobs

### Callbacks

- Depois do commit (job, e-mail, Turbo Stream): `after_*_commit`. `after_create` enfileirando job corre dentro da transaction — o worker lê antes do commit.
- Dentro da transaction (default, derivado): `before_save` / `after_save`.
- Lambda se o corpo cabe numa linha no call site. Método nomeado se for mais que isso.

```ruby
# BAD: job dentro da transaction
after_create -> { ProvisionTenantJob.perform_later(self) }

# GOOD
after_create_commit -> { provision_later }
before_create -> { self.slug ||= generate_slug }
after_update_commit :broadcast_if_needed
```

### Jobs

Solid Queue. `SOLID_QUEUE_IN_PUMA` em produção. Job raso: despacota e chama o trabalho. Sem objeto de serviço à parte.

Quando o trabalho tem dono no modelo: `<verb>_later` enfileira. O job de provisionamento trava a linha e grava o status (`processing` / `success` / `canceled` / `error`); o model não duplica esse fluxo. Esse status é do ciclo da mudança, não diz se o recurso está disponível: disponibilidade tem coluna própria (ex. `published_at`) e é a que os leitores consultam.

```ruby
class Platform::Organization < ApplicationRecord
  after_create_commit :provision_later

  def provision_later = Platform::ProvisionTenantJob.perform_later(self)
end

class Platform::ProvisionTenantJob < ApplicationJob
  def perform(organization)
    return unless begin_provision(organization)

    complete(organization, "success")
  end
end
```

Organizar por namespace se o volume pedir: `app/jobs/organization/provision_job.rb` → `Organization::ProvisionJob`.

Dono do job = módulo que o enfileira (`Platform::`, `Organizations::`, `Authentication::`). Exceções, com porquê: `MailDeliveryJob` é o `delivery_job` do `ApplicationMailer` (um só para qualquer mailer e persistência) e fica no topo; varredura de tenants é **um job por tenant**: a entrada do `recurring.yml` enfileira com `Tenancy::Record.with_each_tenant { Organizations::PurgeMailDeliveriesJob.perform_later }`, o gem serializa o tenant no job e o executa dentro dele, e o job só age no banco em que roda (sem listar tenants nem engolir erro); cada tenant corre, repete e falha sozinho (`Organizations::PurgeMailDeliveriesJob`, `Organizations::PurgeAuditEventsJob`). O plano de controle tem job próprio (`Platform::Purge*Job`). Mailers ficam planos: o nome entra no i18n, na pasta de views e no registro de e-mails, então namespace por módulo é custo sem ganho. Argumento de job vai para a fila e para `failed_executions`: dado sensível é derivado dentro do `perform`.

Provisionamento no contexto do tenant novo; não logar `password_digest`, JWT nem `Authorization`. Cancelar a solicitação não remove o job. Falha ou cancelamento: retry após 1 hora.

`retry_on` / `discard_on` no **primeiro job de produto**, com o erro real:

```ruby
class ApplicationJob < ActiveJob::Base
  retry_on Net::OpenTimeout, Net::ReadTimeout, wait: :polynomially_longer, attempts: 5
  discard_on ActiveJob::DeserializationError
  discard_on ActiveRecord::RecordNotFound
end
```

Não descomentar o stub do gerador “por precaução”. O resto sobe para o Solid Queue registrar a falha.

Periódico: `config/recurring.yml` (já há limpeza do Solid Queue). Sem `whenever`.

## Hotwire e views

### Turbo Frames

`turbo_frame_tag` para o pedaço que substitui. `loading: "lazy"` se o conteúdo for caro ou abaixo da dobra. `target: "_top"` para sair do frame. Não estilizar o `<turbo-frame>` — estilizar o conteúdo.

```erb
<%= turbo_frame_tag dom_id(@project, :records), loading: "lazy",
                    src: project_records_path(@project) do %>
  <p><%= t(".loading") %></p>
<% end %>
```

### Turbo Streams

Resposta do request (conta, toasts). O relógio de retry chama `Turbo.visit` com `replace` quando chega a zero. Ao vivo (grade de registros, progresso da publicação, provisionamento do ambiente): `broadcast_*` / `turbo_stream_from` pelo Solid Cable. O nome assinado do stream é portador: stream que só um usuário pode ver usa um canal que autoriza pela sessão do Cable (`OrganizationProvisioningChannel < Turbo::StreamsChannel`, `channel:` no `turbo_stream_from`). A conexão do Cable resolve tenant e sessão como o HTTP (`ApplicationCable::Connection`); o canal autoriza como o GET da tela. Gravação que pula callbacks (`update_columns`, como em `discard`/`restore`) chama o broadcast e a auditoria explicitamente.

Drive troca `<body>` e mescla `<head>`; `<html>` permanece. `lang` e `data-theme` vêm do layout. O cliente só replica na visita ou no Stream. Stimulus antecipa o select de aparência. Sem `data-turbo=false` por causa do tema.

### HTML só no servidor

JS não monta markup. Se precisar de HTML novo no cliente, buscar partial renderizado.

```javascript
// BAD: XSS, fura helper Rails
this.listTarget.insertAdjacentHTML("beforeend", `<div>${body}</div>`)

// GOOD
const response = await fetch("/comments", {
  method: "POST",
  headers: { "Accept": "text/html", "X-CSRF-Token": this.csrfToken },
  body: new URLSearchParams({ "comment[body]": body })
})
this.listTarget.insertAdjacentHTML("beforeend", await response.text())
```

### Stimulus

Um controller por arquivo, nome pela função: `clipboard_controller.js`. No topo: `static targets`, `static values`, `static outlets`, `static classes`. Estado interno em campo privado (`#timer`). Métodos em três blocos: Lifecycle, Actions, Private.

```javascript
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [ "form", "status" ]
  static values  = { delay: { type: Number, default: 1000 } }
  #timer = null

  // Lifecycle
  connect()    { this.element.addEventListener("input", this.#schedule) }
  disconnect() { clearTimeout(this.#timer) }

  // Actions
  save() {
    this.formTarget.requestSubmit()
    this.statusTarget.textContent = "Saved"
  }

  // Private
  #schedule = () => {
    clearTimeout(this.#timer)
    this.#timer = setTimeout(() => this.save(), this.delayValue)
  }
}
```

Modal: componente daisyUI ([legacy-shell.md](./legacy-shell.md)) na casca atual; diálogo `Ui::` ([style.md](./style.md#componentes)) na nova. Nunca `<dialog>` solto.

### Listagens

Query no modelo (`listed_by` + `Model.listing`). Ações de tela (`new` / `show` / `edit` / `destroy`) no controller, porque dependem da rota daquela superfície — não do record. Células saem de `columns`: atributo, tradução em `listings.catalogs` se existir, ou `.name` na associação. `types:` declara o `kind` de cada coluna (os mesmos do catálogo publicado: texto, inteiro, decimal, boolean, data, enumeração, arquivo, relação). A view formata pelo tipo (`listings_cell` / `record_display`); enumeração usa `enum_badge` e pode trazer `values` + `colors` (tons em `Formable::Catalog::ENUM_COLORS`). A coluna de relação na lista de modelo publicado continua a FK (`*_id`) para ordenar; arquivo e N:N (contagem) entram nas colunas mas não no `sorts`; modelo com dono lista `owned_by`; o funil usa a primeira enumeração (senão o primeiro boolean); `equals` casa `id` e inteiros quando a busca é um número; `false` e `0` não são vazio. `Formable::Table#resettable?` liga **Redefinir** quando busca, filtro ou ordenação saem do default.

```ruby
class Platform::Organization < ApplicationRecord
  include Formable::Queryable

  listed_by columns: %w[name slug status plan created_by],
            types: {
              name: :text,
              slug: :text,
              status: { kind: :enumeration, values: STATUSES, colors: { success: "success", error: "error" } },
              plan: { kind: :enumeration, values: PLANS },
              created_by: :relation
            },
            search: %w[name slug],
            filters: { status: STATUSES },
            sorts: %w[name slug status plan],
            default_sort: "slug",
            includes: [ :created_by ]
end
```

```ruby
def index
  @listing = Formable::Table.for(Platform::Organization, params, id: "staff-organizations")
end
```

```erb
<%= render "listings/panel", listing: @listing %>
```

Quando a tela tiver a rota, passar `create_path` (modal de criação a partir de `created_with` no model) e, por record, `show_path` / `edit_path` / `destroy_path` (lambda). Omitir um path desliga o controle. Sem `created_with`, não há Novo. Rótulos de coluna e de valor em `listings.catalogs.<model_i18n_key>`. Partial: `listings/_panel` dentro de `turbo_frame_tag` com `data-turbo-action="advance"` — busca, filtro, ordenação e paginação trocam só o quadro e atualizam a URL. Toolbar e paginação usam `listings_path_with` / `listings_collection_path` (a **index**), nunca `request.path`: o mesmo partial re-renderiza em `turbo_stream` a partir do create/update do membro, e um href de membro com `Turbo-Frame` da listagem vira “Content missing”. **Acessar** abre a ficha (`_top`); **Editar** e **Novo** usam modal no painel; **Excluir** confirma em modal. Botões de linha: ícone + texto. Menus da toolbar: popover daisyUI, não `<details>`. Sem registros: cabeçalho de colunas e rodapé permanecem, corpo sem linhas. Paginação: `Formable::Page` (sem gem). Index de listagem: `content_for :chrome_fill` para a casca não rolar; o card estica até a base da sidebar; o scroll fica no corpo da tabela só quando o conteúdo transborda (sem `scrollbar-gutter`) e o rodapé da caixa permanece visível.

### Ficha Formable

No model, ao lado de `listed_by`:

```ruby
shown_by :id, :name, :identifier
edited_by :name
created_with :name
```

- Ficha (show/edit): campos de `shown_by`. Em edição, só `edited_by` vira input (`edited_by` ⊆ `shown_by`).
- Criação: só `created_with`, sempre pelo modal da listagem (sem tela `new`).
- Concern `Formable::Screen`: `show_record` / `edit_record` renderizam `formable/show` e `formable/edit` se o controller não tiver template próprio. Show e edit compartilham `formable/_record` (página ou modal). Troca de modo na página via Turbo Drive; modais via turbo-frame + dialog daisyUI.
- Extra na ficha (membros, papéis, grupos do usuário): `Formable::RelationList` só leitura no show; edição N:N no picker, no **mesmo** card de gestão (`card card-border bg-base-200`). `main` com extras: `gap-4` (show do grupo), não o `gap-6` da account. Templates tenant/admin iguais são aceitáveis se o controller já mapeia `path`.
- Interseção de `has_many :groups` com `Group.visible_to` (os dois fazem `joins(:memberships)`): `where(id: visible_to)`, não `merge` — o merge AND-a o mesmo join e esconde o grupo partilhado.

### Partials e DOM

Collection render usa `to_partial_path` e cacheia melhor.

```erb
<%# BAD %>
<% @posts.each do |post| %>
  <article><h2><%= post.title %></h2></article>
<% end %>

<%# GOOD %>
<%= render @posts %>

<%# BAD %>                    <%# GOOD %>
<div id="post-<%= @post.id %>">
<%= tag.div id: dom_id(@post) do %>
```

`dom_id` / `dom_class` batem com o que `broadcast_*` emitiria.

### Tag helpers e I18n

- `tag.div`, `tag.p`, `tag.a` em vez de HTML concatenado.
- `link_to` navega; `button_to` muda estado (POST/PATCH/DELETE).
- Texto de tela: `t(".key")` (`en` e `pt-BR`). Lookup preguiçoso resolve pelo path da view. Identifiers, rotas e chaves JSON em inglês.
- `number_to_currency`, `number_with_delimiter`, `time_ago_in_words` — não formatar na mão.
- Sem `<script>` no ERB. Comportamento via `data-controller` / `data-action`.

### HTML safety

```erb
<%= comment.body.html_safe %>
<%# BAD: XSS %>

<%= comment.body %>
<%# GOOD: escape padrão %>

<%= sanitize(comment.rich_body, tags: %w[p a em strong], attributes: %w[href]) %>
```

Nunca `.html_safe` em input do usuário.

## Erros

Nunca `rescue => e` — pega `SystemExit`. Classe específica. `rescue StandardError => e` só no topo de job. Se pegou: loga com contexto ou relança. Não `nil` silencioso. `Rails.error.report(exception, context: { ... })` para observabilidade.

```ruby
# BAD
begin; external_api.fetch; rescue => e; nil; end

# GOOD
begin
  external_api.fetch
rescue ExternalAPI::TimeoutError => e
  Rails.logger.warn "API timeout: #{e.message}"
  retry_with_backoff
rescue ExternalAPI::ClientError => e
  Rails.error.report(e, context: { endpoint: external_api.endpoint })
end
```

`rescue_from` no controller da **superfície**. HTML: 404/403 de domínio são resposta da app. Páginas estáticas em `public/` são o erro **não tratado** ([legacy-shell.md](./legacy-shell.md#erros-não-tratados)). API: JSON, sem diálogo nativo do browser.

```ruby
class ApplicationController < ActionController::Base
  rescue_from ActiveRecord::RecordNotFound, with: :not_found
end
```

## Performance e cache

- Fragment: `<% cache @post do %>`. Expira em `@post.updated_at`. Collection: `<%= render partial: "post", collection: @posts, cached: true %>`.
- `Rails.cache.fetch(key, expires_in: 1.hour) { ... }`. Solid Cache é o store — sem Redis.
- Toda chave passa por `Tenancy::CacheNamespace` (`env:slug` no tenant, `env:_` no apex/admin). Callable lazy no store — não constantear `Tenancy::*` em initializer/`after_initialize` (boot do `assets:precompile`). Se trocar `Rails.cache` no teste, passe `namespace: -> { Tenancy::CacheNamespace.call }`.
- Solid Cache em produção: `config.solid_cache.connects_to = { database: { writing: :cache } }` (Symbol). Sem `database: cache` no `cache.yml` (vira shard e 500 no tenant). Sem `writing: cache` em YAML (String → `InvalidConfigurationError` no boot).
- Índice em toda FK e em coluna que você filtra ou ordena. Composto quando a query usa várias juntas. Na mesma migration da coluna.
- `pluck` para uma ou duas colunas; `select` para subset como record. `size` se a relation já carregou; `count` se não.
- Cache de permissão vive só na instância do usuário do pedido; nunca em classe, módulo ou `Rails.cache`.
- Orçamento de consultas é exato: PR que reduz consultas atualiza o número e registra antes → depois.

Não cachear fragmento no v1 “por precaução”. `touch` / `counter_cache` só quando a tela precisar.

## Segurança no código

- CSRF ligado. Sem desligar `protect_from_forgery`.
- URL assinado do Active Storage não autoriza o download. Quem autoriza é a leitura do registro (`visible_to` para `read`); o `signed_id` só expira (10 minutos). O hop que entrega os bytes repete a mesma verificação.
- Cookie de sessão **sem** `Domain=.apex`. `httponly`, `same_site: :lax`, `secure` em produção.

```ruby
cookies.signed.permanent[:session_token] = {
  value: session.session_token,
  httponly: true,
  same_site: :lax,
  secure: Rails.env.production?
}
```

- Credencial de navegador emitida no tenant (cookie assinado, `signed_id`, `generates_token_for`) leva o tenant no `purpose`, como `Authentication::SessionLifecycle#session_token`: os ids recomeçam em 1 em cada banco e o nome da classe é o mesmo em todos, então sem isso o token de um tenant vale no host de outro.
- Segredos: credentials ou env ([infra.md](../guides/infra.md)). Nunca no código. `Rails.application.credentials.dig(...)`.
- `allow_browser versions: :modern` já está em `ApplicationController`.
- Limite de taxa: só pelo concern `RateLimits` (teto e janela no catálogo `LIMITS`; `limit_rate` no controller, contadores em duas etapas quando só um resultado conta). Sem `rate_limit` do Rails, `rate_limiting` nem contador em `Rails.cache` soltos.
- CSP em `config/initializers/content_security_policy.rb`: `:self`, nonce no importmap e no `style-src` (fora de `HERB_DEV`), sem `unsafe-inline` de script. O `style-src` não leva `'unsafe-inline'` para acomodar o `<style>` do Turbo; o nonce que o Turbo já copia é que autoriza essa folha. Fontes Outfit (Bunny/Google) na allowlist. Sem CDN extra sem decisão.

## Organização de pastas

```
app/
  controllers/concerns/
    authentication.rb               # cookie; sobrepor session_class / URLs
    platform/authentication.rb      # overlay do plano de controle (apex e admin)
    organizations/authentication.rb # overlay do tenant (`{slug}`)
  controllers/api/                  # ActionController::API; overlay Api::Authentication
  models/formable/             # Catalog, Page, Queryable, Table, Presentable, Form
  controllers/concerns/formable/ # Screen (show/edit genéricos)
  models/concerns/             # transversais; authentication/ = o que o fluxo de credenciais partilha
  controllers/concerns/authentication/ # fluxos de credencial (SignIn, SignUp, …)
  models/authorization/        # Checker, Graph, Authorizable
  models/<model>/              # concern específico do model
  javascript/controllers/      # Stimulus
  jobs/                        # um namespace por módulo dono (platform/, organizations/, authentication/)
  mailers/ helpers/ views/
lib/                           # infraestrutura sem domínio (autoload_lib): `log_context/`; tarefas em lib/tasks
config/
  initializers/                # um assunto por arquivo; sem initializer “deus” (>50 linhas)
  deploy.yml                   # Kamal — ver guides/infra.md
  recurring.yml
test/controllers/ models/ system/ fixtures/
```
Núcleo e addons (`Web`, `Authorization`, `Platform`, `Organizations`, …): [hosts-and-modules.md](../architecture/hosts-and-modules.md). `ActiveRecord` no módulo dono da tabela. Sem classe com o nome do módulo (`app/models/platform.rb` só o `table_name_prefix`; `app/models/platform/user.rb` é `Platform::User`). Autenticação: módulo `Authentication` (algoritmo) + overlay `Platform::Authentication`. Autorização: `Graph` / `Checker` / `Authorizable`; overlay em `applies?`. Catálogo de recursos no `Permission` da persistência, não no módulo `Platform` nem em `Authorization`. Classes **não** cruzam conexão. Um módulo não lê tabela do outro; passa por caso de uso. Sem lógica de aplicação em `lib/` (se importa model, mora em `app/`).

### Onde colocar um concern novo

1. Serve a **um** model ⇒ `app/models/<model>/<concern>.rb` (`<Model>::<Concern>`).
2. Serve às **duas persistências** (`Platform::` e `Organizations::`) ⇒ `app/models/concerns/`, **sem repetir o nome da classe que o inclui**: nome de capacidade (`AccountProfile`, `SentMailLog`) ou `Namespace::Nome` (como `Authorization::Graph`). Módulo e classe nunca compartilham o nome.
3. É parte do **fluxo de credenciais** (senha, e-mail verificado, sessão, código de uso único) ⇒ namespace `Authentication::` (`models/concerns/authentication/`, `controllers/concerns/authentication/`, `jobs/authentication/`). Fica de fora o que só pertence à tela Account (`AccountSettings`, `AccountProfile`) e o registro de e-mails.
4. Telas que staff e tenant repetem (grupos, papéis) ⇒ concern de controller no namespace do domínio (`app/controllers/concerns/authorization/`, `Authorization::GroupAdministration`) com as ações; o controller de cada superfície só define os ganchos da sua persistência (classe, busca por ação, escopo listado, paths, contexto do `allow?`), e o model, os da regra (`Authorization::GroupAssignment`, `RoleGrant`). Gancho não tem padrão: o que falta estoura, não cai numa permissão.
5. Não existe módulo de e-mail (`Mail` é a gem): o e-mail vive em `ApplicationMailer`; o que grava o registro é um concern transversal.
6. Um concern, uma responsabilidade: se um concern passa a misturar duas (credencial de senha + verificação de e-mail), extrair a segunda.

Infraestrutura que não é de nenhum módulo de domínio (formatação de log, subscriber de erros) mora em `lib/<namespace>/`, no mesmo molde: o namespace é só o diretório (sem `lib/<namespace>.rb` com comportamento) e cada arquivo é uma classe ou módulo com uma responsabilidade (`LogContext::RequestTags`, `LogContext::Formatter`, `LogContext::ErrorSubscriber`, `LogContext::Job`). Teste espelho em `test/lib/`.

### Auditar um model

Decisão e contrato: [ADR 0005](../architecture/decisions/0005-trilha-de-auditoria.md). Para auditar um model (da persistência que for):

1. `include Audit::Auditable` e `audited trail: <Trilha>` (`Platform::AuditEvent`; a do tenant, `Organizations::AuditEvent`), com `only:` / `except:` quando nem todo campo deve entrar.
2. Registrar a categoria (nome do model em snake_case) e as ações no `audit_catalog` **da trilha**; sem isso a escrita falha.
3. Rótulos: `audit_label` no model se `name` não bastar; `audit_extra` para colunas que só aquela trilha tem; `audit_update_action(diff)` para nomear a transição (`status_changed`).
4. I18n da categoria e das ações em `activerecord.attributes.<trilha>.category` / `.action`, `en` e `pt-BR`.
5. Operação que apaga e recria linhas (`replace_*`): `audit_replacement`, um evento com `{added, removed}`.
6. Só alguns momentos (o ciclo de publicação de `Organizations::Model`): sem `audited`; o model implementa `audit_label` e chama `Audit::Recorder.record(trail:, action:, auditable: self)` onde o fato acontece, dentro da transação.

Uma trilha nova (outra persistência) é uma classe com `include Audit::Trail`, `audit_catalog` e `def self.current_actor`, mais a tabela com as colunas de `platform_audit_events`.

Stimulus: `<nome>_controller.js`. Concern de um model: `app/models/<model>/<concern>.rb` → `<Model>::<Concern>`. Rake: `lib/tasks/<namespace>.rake`.

## Testes

Convenções, espelho 1:1, camadas e o que não testar: [testing.md](./testing.md). Negativos e jornada da banca: [behavior.md](../product/behavior.md) § Testes.

## Migrations

- `change` quando for reversível. `up`/`down` só em dado irreversível.
- PK inteira. `t.references ..., foreign_key: true`. `null: false` / `default:` quando a regra for “sempre tem”. `t.timestamps` (cache key e ordem).
- Índice na mesma migration da coluna que você filtra/ordena.
- Catálogo do tenant: só evolução **aditiva** ([behavior.md](../product/behavior.md)). Um host SQLite: não copiar `disable_ddl_transaction!` / `algorithm: :concurrently` de Postgres.

```ruby
class AddStatusToProjects < ActiveRecord::Migration[8.0]
  def change
    add_column :projects, :status, :integer, default: 0, null: false
    add_index  :projects, :status
  end
end
```

Coluna nova: add com default, deploy, backfill se precisar. Remover coluna: parar de usar no código (deploy), depois dropar (deploy).

## Tooling local

- `bin/dev` — Puma + `tailwindcss:watch`. Solid Queue no Puma só com `SOLID_QUEUE_IN_PUMA`.
- `bin/dev-herb` — o mesmo, mais `bin/herb dev`.
- `bin/rubocop`, `bin/brakeman`, `bin/bundler-audit`, `bin/importmap audit`, `bin/herb analyze`, `bin/rails test`.
- A trava de merge é o workflow em [infra.md](../guides/infra.md) (inclui Herb e `test:system`). `bin/ci` é o runner Rails gerado; não é a lista do GitHub.

Herb: LSP no editor; CI só `bin/herb analyze` (sem formatter).

## Manutenção

- Não misturar refactor com feature.
- Uma gem nova = decisão em [overview.md](../architecture/overview.md).
- Código morto apaga. Git lembra.
- Não alterar `.github/workflows` nem `config/deploy.yml` sem ser o assunto da mudança.
- `bundle outdated` de vez em quando. Um major bump por PR. Ler o changelog.

### Antes de encerrar uma mudança de código

- RuboCop (omakase) no que tocou
- Testes da área ([testing.md](./testing.md)); system test só se o fluxo da banca mudou
- Sem N+1 novo (log de development / strict loading)
- Strong params / schema publicado em todo create/update
- Sem `.html_safe` em input do usuário
- Callbacks async em `*_commit`
- Migration reversível; índice se filtrou/ordenou coluna nova
- Sem segredo hardcoded
