# O histórico de registros que um leitor pode ler (ADR 0005, revisão da onda 6, § Leitura): os
# eventos `record.*` do tenant corrente, com o recorte na própria relação, antes de qualquer busca,
# contagem ou paginação. Precisa de `audit:read` e de `read` no modelo e projeto do evento; o modelo
# tem de existir, estar publicado e ser do projeto. Com `all`, todos os eventos do modelo, inclusive
# de registro na lixeira ou purgado. Só com `own`, e só em modelo com dono: os do registro ativo que
# é do leitor e foi gravado com ele como dono. Quem não tem `all` no modelo não recebe ids de dono.
class Organizations::RecordHistory
  OWNER_KEY = "owned_by".freeze

  def initialize(reader)
    @reader = reader
  end

  # Todos os eventos legíveis do tenant, sem ordem: quem lista (Atividade) ordena.
  def events
    readable(Organizations::Model.all)
  end

  # Os eventos de um registro, do mais recente para o mais antigo. A chave é modelo + id: o tipo
  # gravado é a classe do catálogo e muda entre versões.
  def for_record(schema_model, id)
    readable(Organizations::Model.where(id: schema_model.id))
      .where(model_id: schema_model.id, auditable_id: id)
      .order(created_at: :desc, id: :desc)
  end

  private
  def readable(models)
    return Organizations::AuditEvent.none unless @reader.allow?("audit", :read)

    every, own = grants(models)
    conditions = []
    conditions << Organizations::AuditEvent.where([ :model_id, :project_id ] => every.map { |model| [ model.id, model.project_id ] }) if every.any?
    own.each { |model| conditions << owned_events(model) }
    return Organizations::AuditEvent.none if conditions.empty?

    redact(Organizations::AuditEvent.where(category: "record").and(conditions.reduce(:or)), own.map(&:id))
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
    columns = (Organizations::AuditEvent.column_names - %w[ metadata diff ]).map { |name| table[name] }
    owned = Organizations::AuditEvent.sanitize_sql([ "model_id IN (?)", model_ids ])
    key = Organizations::AuditEvent.connection.quote(OWNER_KEY)
    redacted = relation.select(*columns, Arel.sql(<<~SQL.squish), Arel.sql(<<~SQL.squish))
      CASE WHEN #{owned} THEN json_remove(metadata, '$.owned_by_id') ELSE metadata END AS metadata
    SQL
      CASE WHEN #{owned} THEN json_remove(
        CASE WHEN json_type(diff, '$.changed') = 'array'
          THEN json_replace(diff, '$.changed', json((SELECT json_group_array(value) FROM json_each(diff, '$.changed') WHERE value <> #{key})))
          ELSE diff END,
        '$.values.#{OWNER_KEY}')
      ELSE diff END AS diff
    SQL
    Organizations::AuditEvent.from(redacted, table.name).readonly
  end
end
