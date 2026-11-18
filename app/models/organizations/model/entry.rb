class Organizations::Model::Entry < Tenancy::Record
  self.abstract_class = true
  self.inheritance_column = nil

  include Formable::Queryable
  include Schema
  include Payload
  include Links
  include Choices
  include AttachmentAccess
  include History

  FILE_CONTENT_TYPES = %w[ image/png image/jpeg image/webp application/pdf ].freeze
  FILE_MAX_BYTES = 5.megabytes
  FILE_URL_TTL = 10.minutes
  FILE_ACCEPT = FILE_CONTENT_TYPES.join(",")
  TRASH_TTL = 30.days

  # Apagar manda à lixeira (ADR 0010): toda leitura do registro vê só as linhas sem marca. Só a
  # restauração, a purga, a unicidade e as pré-checagens da publicação contam a lixeira.
  default_scope { where(discarded_at: nil) }

  validate :catalog_values
  validate :composite_keys
  before_destroy :keep_referenced
  after_destroy_commit :broadcast_grid_refresh

  # record_type lives on the untenanted primary DB; the constant includes the tenant slug so two
  # SQLite files cannot share an Active Storage identity. CatalogCache keeps one class per catalog
  # version, so a republish or another tenant cannot leak columns.
  def self.for(schema_model)
    ensure_loadable!(schema_model)

    CatalogCache.fetch(current_tenant, schema_model, class_name_for(schema_model)) do |klass|
      klass.load_catalog!(schema_model)
    end
  end

  # A classe do catálogo aplicado agora, fora do cache: a publicação lê no meio de uma transação.
  def self.fresh_for(schema_model)
    ensure_loadable!(schema_model)

    CatalogCache.build(class_name_for(schema_model)).tap { |klass| klass.load_catalog!(schema_model) }
  end

  # `project:` is the model's project identifier, when the caller already has it.
  def self.visible_to(user, schema_model, action:, project: nil)
    project ||= Organizations::Project.where(id: schema_model.project_id).pick(:identifier)
    resource = schema_model.identifier
    return none unless user.allow?(resource, action, project:, scope: :own)

    if !schema_model.owned? || user.allow?(resource, action, project:, scope: :all)
      all
    else
      where(owned_by_id: user.id)
    end
  end

  # One query over the tables of several published models (`project` loaded): `yield(model, scope)`
  # turns each model's records, already cut to what `user` may do with them (`visible_to`), into a
  # SELECT with the same columns, and their rows come back together. A model the person cannot reach
  # gives no SELECT. The home reads its recent records and its counts this way, so the number of
  # queries does not grow with the number of tables.
  def self.rows_across(user, models, action: :read)
    selects = models.filter_map do |model|
      project = model.project.identifier
      next unless user.permitted_project?(project) && user.allow?(model.identifier, action, project:, scope: :own)

      "SELECT * FROM (#{yield(model, self.for(model).visible_to(user, model, action:, project:)).to_sql})"
    end
    selects.any? ? connection.select_rows(selects.join(" UNION ALL ")) : []
  end

  def self.with_discarded = unscope(where: :discarded_at)

  def self.discarded = with_discarded.where.not(discarded_at: nil)

  # Apaga em definitivo o que está na lixeira há mais de `TRASH_TTL`, em todos os modelos publicados, na
  # ordem em que foi apagado: quem aponta foi à lixeira antes do alvo e sai antes dele. O `destroy`
  # solta os anexos.
  def self.purge_discarded
    expired = Organizations::Model.live.where.not(physical_table_name: [ nil, "" ]).flat_map do |model|
      self.for(model).discarded.where(discarded_at: ...TRASH_TTL.ago).pluck(:discarded_at, :id).map { |at, id| [ at, id, model ] }
    end
    expired.sort_by { |at, id, _| [ at, id ] }.each { |_, id, model| self.for(model).discarded.find_by(id:)&.destroy }
  end

  def self.human_attribute_name(attribute, options = {})
    attribute_labels[attribute.to_s] || super
  end

  def self.model_name
    @model_name ||= ActiveModel::Name.new(self, nil, "Record")
  end

  def self.class_name_for(schema_model)
    "#{current_tenant.camelize}#{schema_model.assigned_table_name.camelize}"
  end
  private_class_method :class_name_for

  def self.ensure_loadable!(schema_model)
    reason = if !schema_model.live?
      "unpublished model"
    elsif schema_model.physical_table_name.blank?
      "missing physical table"
    elsif current_tenant.blank?
      "no tenant"
    end
    raise ArgumentError, reason if reason
  end
  private_class_method :ensure_loadable!

  # O nome do registro: o valor do campo de exibição, ou "Modelo 42" quando ele falta ou está vazio.
  def display_label
    if (rule = self.class.display_rule)
      kind = Organizations::AttributeKind.fetch(rule[:kind])
      value = read_attribute(rule[:column])
      return kind.format(value).to_s unless kind.empty_value?(value)
    end

    [ self.class.schema_display_name, id ].compact.join(" ")
  end

  # À lixeira, se nenhum registro visível aponta para este; a validação não corre (o registro sai como está).
  # `actor` é quem pede (nil: o sistema), gravado no histórico junto com a marca.
  def discard(actor: nil)
    if referenced?
      errors.add(:base, :restrict_dependent)
      return false
    end

    change_state("discarded", Time.current, actor:)
  end

  # Volta da lixeira, se cada alvo das suas relações ainda está visível.
  def restore(actor: nil)
    if dangling_relation?
      errors.add(:base, :dangling_relation)
      return false
    end

    change_state("restored", nil, actor:)
  end

  # Só o sinal: quem tem a grade aberta a recarrega pelo próprio GET, no próprio recorte. Uma rajada
  # vira um refresh (debounce); quem gravou não o recebe (request id do Turbo).
  def broadcast_grid_refresh
    Turbo::StreamsChannel.broadcast_refresh_later_to(self.class.grid_stream_name)
  end

  def self.grid_stream_name = Organizations::Model.stream_name(schema_model_id, :records)

  private
  def dangling_relation?
    self.class.catalog_rules.any? do |rule|
      next false unless rule[:kind] == "relation" && RELATION_CARDINALITIES.include?(rule[:cardinality])

      id = read_attribute(rule[:column])
      target = Organizations::Model.find_by(id: rule[:related_model_id]) if id.present?
      next false unless target&.live?

      !self.class.for(target).exists?(id:)
    end
  end

  def keep_referenced
    return unless referenced?

    errors.add(:base, :restrict_dependent)
    throw :abort
  end

  def referenced?
    return false if self.class.schema_model_id.blank?

    attributes = Organizations::ModelAttribute.where(
      kind: "relation",
      related_model_id: self.class.schema_model_id,
      cardinality: RELATION_CARDINALITIES
    ).where.not(applied_at: nil).includes(:model)

    attributes.any? do |attribute|
      source = attribute.model
      next false unless source&.live? && source.physical_table_name.present?

      klass = self.class.for(source)
      scope = klass.where(attribute.column_name => id)
      scope = scope.where.not(id: id) if klass == self.class
      scope.exists?
    end
  end

  def catalog_values
    self.class.catalog_rules.each do |rule|
      next if rule[:kind] == "file"

      kind = Organizations::AttributeKind.fetch(rule[:kind])
      value = read_attribute(rule[:column])
      errors.add(rule[:column], :blank) if rule[:required] && kind.presence_checked? && value.blank?
      validate_kind(kind, rule)
      validate_uniqueness(rule, value)
    end
    validate_files
  end

  def validate_files
    self.class.file_param_names.each do |name|
      rule = self.class.catalog_rule_for(name)
      attachment = public_send(name)
      if rule[:required] && !attachment.attached?
        errors.add(name, :blank)
        next
      end
      next unless attachment.attached?

      blob = attachment.blob
      errors.add(name, :content_type) unless FILE_CONTENT_TYPES.include?(blob.content_type.to_s)
      errors.add(name, :file_too_large) if blob.byte_size > FILE_MAX_BYTES
      tenant = Tenancy::Record.current_tenant
      errors.add(name, :invalid) unless tenant.present? && blob.key.to_s.start_with?("#{tenant}/")
    end
  end

  def validate_kind(kind, rule)
    error = kind.form_error(read_attribute_before_type_cast(rule[:column]), enum_values: rule[:enum_values])
    errors.add(rule[:column], error) if error
  end

  def composite_keys
    self.class.unique_key_rules.each do |rule|
      next unless new_record? || rule[:columns].any? { |column| will_save_change_to_attribute?(column) }

      values = rule[:columns].map { |column| read_attribute(column) }
      next if values.any? { |value| value.nil? || value == "" }

      scope = self.class.with_discarded.where(rule[:columns].zip(values).to_h)
      scope = scope.where.not(id:) if persisted?
      errors.add(:base, :taken, attributes: rule[:labels].to_sentence) if scope.exists?
    end
  end

  # A corrida entre a validação e o INSERT cai no índice: vira o mesmo `:taken`, nunca um 500.
  def add_unique_violation(error)
    columns = error.message[/UNIQUE constraint failed: ([\w., ]+)/, 1].to_s.split(",").map { |name| name.strip.split(".").last }
    if columns.one? && self.class.catalog_rule_for(columns.first)
      errors.add(columns.first, :taken)
    else
      labels = columns.map { |column| self.class.attribute_labels[column] || column }
      errors.add(:base, :taken, attributes: labels.to_sentence)
    end
  end

  def validate_uniqueness(rule, value)
    return unless rule[:unique]
    return if value.blank?

    scope = self.class.with_discarded.where(rule[:column] => value)
    scope = scope.where.not(id:) if persisted?
    errors.add(rule[:column], :taken) if scope.exists?
  end
end
