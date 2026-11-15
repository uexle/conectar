# O histórico de registros que um leitor pode ler (ADR 0005, revisão da onda 6, § Leitura): os
# eventos `record.*` do tenant corrente, com o recorte na própria relação, antes de qualquer busca,
# contagem ou paginação. Precisa de `audit:read` e de `read` no modelo e projeto do evento; o modelo
# tem de existir, estar publicado e ser do projeto. Com `all`, todos os eventos do modelo, inclusive
# de registro na lixeira ou purgado. Só com `own`, e só em modelo com dono: os do registro ativo que
# é do leitor e foi gravado com ele como dono. Quem não tem `all` no modelo não recebe ids de dono.
# Os vínculos de cada evento (`diff["links"]`) seguem a mesma regra pelo modelo da outra ponta; os
# extras de linha auxiliar de cada vínculo, pelo modelo auxiliar (só com `all`).
class Organizations::RecordHistory
  OWNER_KEY = "owned_by".freeze

  def initialize(reader)
    @reader = reader
  end

  # Todos os eventos legíveis do tenant, sem ordem: quem lista (Atividade) ordena.
  def events
    readable
  end

  # Os eventos de um registro, do mais recente para o mais antigo. A chave é modelo + id: o tipo
  # gravado é a classe do catálogo e muda entre versões.
  def for_record(schema_model, id)
    readable(schema_model.id)
      .where(model_id: schema_model.id, auditable_id: id)
      .order(created_at: :desc, id: :desc)
  end

  private
  # O evento segue o modelo do evento; cada vínculo dele, o modelo da outra ponta (de qualquer modelo).
  def readable(model_id = nil)
    return Organizations::AuditEvent.none unless @reader.allow?("audit", :read)

    every, own = grants(Organizations::Model.all)
    events_every, events_own = [ every, own ].map { |models| model_id ? models.select { |model| model.id == model_id } : models }
    conditions = []
    conditions << Organizations::AuditEvent.where([ :model_id, :project_id ] => events_every.map { |model| [ model.id, model.project_id ] }) if events_every.any?
    events_own.each { |model| conditions << owned_events(model) }
    return Organizations::AuditEvent.none if conditions.empty?

    redacted = redact(Organizations::AuditEvent.where(category: "record").and(conditions.reduce(:or)), events_own.map(&:id))
    cut_links(redacted, every, own)
  end

  # Os modelos publicados com projeto, separados por alcance: `all` e só `own` (este, só com dono).
  def grants(models)
    every, own = [], []
    models.live.joins(:project).select("organizations_models.*", "organizations_projects.identifier AS project_identifier").each do |model|
      project = model.project_identifier
      if @reader.allow?(model.identifier, :read, project:, scope: :all)
        every << model
      elsif model.owned? && model.physical_table_name.present? && @reader.allow?(model.identifier, :read, project:, scope: :own)
        own << model
      end
    end
    [ every, own ]
  end

  # Registro ativo do leitor e evento gravado com ele como dono: o antigo dono perde tudo, o novo
  # vê só o que foi gravado depois de ser dono.
  def owned_events(model)
    records = Organizations::Model::Entry.for(model).where(owned_by_id: @reader.id).select(:id)
    Organizations::AuditEvent
      .where(model_id: model.id, project_id: model.project_id, auditable_id: records)
      .where("json_extract(metadata, '$.owned_by_id') = ?", @reader.id)
  end

  # Nos modelos sem `all`, tira o dono da metadata e do diff (`changed` e `values`). A troca é uma
  # subconsulta com o nome da tabela: busca, contagem, paginação e `pluck` só veem o que já saiu.
  def redact(relation, model_ids)
    return relation if model_ids.empty?

    table = Organizations::AuditEvent.arel_table
    owned = table[:model_id].in(model_ids)
    item = Arel::Table.new(:item)
    others = Arel::SelectManager.new
      .project(function("json_group_array", item[:value]))
      .from(Arel::Nodes::TableAlias.new(function("json_each", table[:diff], "$.changed"), item.name))
      .where(item[:value].not_eq(OWNER_KEY))
    changed = Arel::Nodes::Case.new
      .when(function("json_type", table[:diff], "$.changed").eq("array"))
      .then(function("json_replace", table[:diff], "$.changed", function("json", Arel::Nodes::Grouping.new(others.ast))))
      .else(table[:diff])
    metadata = Arel::Nodes::Case.new.when(owned).then(function("json_remove", table[:metadata], "$.owned_by_id")).else(table[:metadata])
    diff = Arel::Nodes::Case.new.when(owned).then(function("json_remove", changed, "$.values.#{OWNER_KEY}")).else(table[:diff])
    redacted = relation.select(*columns(table, except: %w[ metadata diff ]), metadata.as("metadata"), diff.as("diff"))
    Organizations::AuditEvent.from(redacted, table.name).readonly
  end

  # Em `diff["links"]`, só as entradas cuja outra ponta o leitor lê: `all` no modelo dela, ou só `own`
  # (modelo com dono) com a ponta ativa, dele agora e gravada com ele como dono; destas sai o
  # `owner_id`. Se alguma sai, `links_hidden`; se nenhuma sobra, sai `links`. Os extras de uma linha
  # auxiliar (`changed`/`values` da entrada) só ficam com `all` no modelo auxiliar; senão saem e o diff
  # ganha `link_extras_hidden`. Também é subconsulta.
  def cut_links(relation, every, own)
    table = Organizations::AuditEvent.arel_table
    diff = table[:diff]
    link = Arel::Table.new(:link)
    field = ->(key) { function("json_extract", link[:value], "$.#{key}") }
    seen = every.any? ? field.("target_model_id").in(every.map(&:id)) : Arel::Nodes::False.new
    owned = own.map do |model|
      records = Organizations::Model::Entry.for(model).where(owned_by_id: @reader.id).select(:id)
      Arel::Nodes::Grouping.new(Arel::Nodes::And.new([
        field.("target_model_id").eq(model.id), field.("owner_id").eq(@reader.id), field.("target_id").in(records.arel)
      ]))
    end
    visible = Arel::Nodes::Or.new([ seen, *owned ])
    extras = extras_seen(every, field)
    with_extras = function("json_type", link[:value], "$.changed").not_eq(nil).or(function("json_type", link[:value], "$.values").not_eq(nil))
    owner = Arel::Nodes::Case.new.when(seen).then(link[:value]).else(function("json_remove", link[:value], "$.owner_id"))
    entry = Arel::Nodes::Case.new.when(extras).then(owner).else(function("json_remove", owner, "$.changed", "$.values"))
    kept = function("json", function("json_group_array", Arel::Nodes::InfixOperation.new("ORDER BY", function("json", entry), link[:key])).filter(visible))
    hidden = [ "$.links_hidden", function("json", "true") ]
    total = Arel.star.count
    shown = Arel.star.count.filter(visible)
    summary = Arel::Nodes::Case.new
      .when(total.eq(0)).then(diff)
      .when(Arel::Nodes::Equality.new(shown, Arel::Nodes.build_quoted(0))).then(function("json_set", function("json_remove", diff, "$.links"), *hidden))
      .when(Arel::Nodes::LessThan.new(shown, total)).then(function("json_set", diff, "$.links", kept, *hidden))
      .else(function("json_set", diff, "$.links", kept))
    stripped = Arel.star.count.filter(Arel::Nodes::And.new([ visible, Arel::Nodes::Not.new(extras), with_extras ]))
    mark = Arel::Nodes::Case.new.when(Arel::Nodes::GreaterThan.new(stripped, Arel::Nodes.build_quoted(0))).then('{"link_extras_hidden":true}').else("{}")
    per_link = Arel::SelectManager.new.project(function("json_patch", summary, mark)).from(Arel::Nodes::TableAlias.new(function("json_each", diff, "$.links"), link.name))
    cut = Arel::Nodes::Case.new
      .when(function("json_type", diff, "$.links").eq("array")).then(Arel::Nodes::Grouping.new(per_link.ast))
      .else(diff)
    Organizations::AuditEvent.from(relation.select(*columns(table, except: %w[ diff ]), cut.as("diff")), table.name).readonly
  end

  # A entrada vem de um auxiliar que o leitor lê com `all`: o atributo N:N dela (modelo e identifier)
  # aponta para um desses auxiliares. Atributo removido ou renomeado não acha nada e esconde os extras.
  def extras_seen(every, field)
    junction_ids = every.select(&:junction?).map(&:id)
    return Arel::Nodes::False.new if junction_ids.empty?

    attributes = Organizations::ModelAttribute.arel_table
    Organizations::ModelAttribute
      .where(kind: "relation", cardinality: "n_to_n", junction_model_id: junction_ids)
      .where(attributes[:model_id].eq(field.("model_id")).and(attributes[:identifier].eq(field.("attribute"))))
      .arel.exists
  end

  def columns(table, except:) = (Organizations::AuditEvent.column_names - except).map { |name| table[name] }

  # Uma função SQL como nó Arel: texto e número viram literais escapados pelo Arel, nunca SQL.
  def function(name, *arguments) = Arel::Nodes::NamedFunction.new(name, arguments.map { |argument| Arel::Nodes.build_quoted(argument) })
end
