class Organizations::Model::Entry < Tenancy::Record
  self.abstract_class = true
  self.inheritance_column = nil

  include Formable::Presentable
  include Formable::Queryable

  SCALAR_KINDS = %w[ text integer decimal boolean date datetime enumeration ].freeze
  RELATION_CARDINALITIES = %w[ n_to_one one_to_one ].freeze
  FILE_CONTENT_TYPES = %w[ image/png image/jpeg image/webp application/pdf ].freeze
  FILE_MAX_BYTES = 5.megabytes
  FILE_URL_TTL = 10.minutes
  FILE_ACCEPT = FILE_CONTENT_TYPES.join(",")
  CHOICE_LIMIT = 20

  class_attribute :attribute_labels, instance_accessor: false, default: {}
  class_attribute :catalog_rules, instance_accessor: false, default: []
  class_attribute :link_rules, instance_accessor: false, default: []
  class_attribute :unique_key_rules, instance_accessor: false, default: []
  class_attribute :schema_display_name, instance_accessor: false
  class_attribute :schema_model_id, instance_accessor: false

  validate :catalog_values
  validate :composite_keys
  before_destroy :keep_referenced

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

  # The signed blob id is not permission. Callers still need a readable attachment.
  def self.attachment_read_status(user, blob)
    tenant = current_tenant
    return :not_found if user.blank? || tenant.blank?
    return :not_found unless blob&.key.to_s.start_with?("#{tenant}/")

    statuses = ActiveStorage::Attachment.where(blob_id: blob.id).map do |attachment|
      attachment_record_status(user, attachment)
    end
    return :not_found if statuses.empty?
    return :ok if statuses.include?(:ok)
    return :forbidden if statuses.include?(:forbidden)

    :not_found
  end

  def self.visible_to(user, schema_model, action:)
    project = Organizations::Project.where(id: schema_model.project_id).pick(:identifier)
    resource = schema_model.identifier
    return none unless user.allow?(resource, action, project:, scope: :own)

    if !schema_model.owned? || user.allow?(resource, action, project:, scope: :all)
      all
    else
      where(owned_by_id: user.id)
    end
  end

  def self.human_attribute_name(attribute, options = {})
    attribute_labels[attribute.to_s] || super
  end

  def self.model_name
    @model_name ||= ActiveModel::Name.new(self, nil, "Record")
  end

  # Registro novo com o valor padrão dos atributos que o têm (formulário *new*).
  def self.new_with_defaults
    new(catalog_rules.filter_map { |rule| [ rule[:column], rule[:default] ] if rule[:default] }.to_h)
  end

  def self.catalog_rule_for(name)
    catalog_rules.find { |rule| rule[:column] == name.to_s || rule[:identifier] == name.to_s }
  end

  def self.scalar_param_names
    catalog_rules.filter_map { |rule| rule[:column] if SCALAR_KINDS.include?(rule[:kind]) }
  end

  def self.relation_param_names
    catalog_rules.filter_map { |rule| rule[:column] if relation_rule?(rule) }
  end

  def self.file_param_names
    catalog_rules.filter_map { |rule| rule[:identifier] if rule[:kind] == "file" }
  end

  def self.with_attached_files
    file_param_names.reduce(all) { |scope, name| scope.public_send(:"with_attached_#{name}") }
  end

  def self.with_catalog_includes
    names = reflect_on_all_associations(:belongs_to).map(&:name)
    scope = names.any? ? includes(*names) : all
    scope.with_attached_files
  end

  def self.extract_payload(raw)
    payload = raw.to_h.stringify_keys
    files = {}
    file_param_names.each do |name|
      files[name] = payload.delete(name) if payload.key?(name)
    end
    links = {}
    extras = []
    link_rules.each do |rule|
      ident = rule[:identifier]
      ids_key = "#{ident}_ids"
      add_key = "#{ident}_add_ids"
      remove_key = "#{ident}_remove_ids"
      if junction_has_extras?(rule)
        extras << rule if payload.key?(ids_key) || payload.key?(add_key) || payload.key?(remove_key)
        payload.delete(ids_key)
        payload.delete(add_key)
        payload.delete(remove_key)
        next
      end

      if payload.key?(ids_key)
        links[rule] = { replace: payload.delete(ids_key) }
      else
        changes = {}
        changes[:add] = payload.delete(add_key) if payload.key?(add_key)
        changes[:remove] = payload.delete(remove_key) if payload.key?(remove_key)
        links[rule] = changes if changes.any?
      end
    end
    [ payload, files, links, extras ]
  end

  def self.allows_relation_id?(rule, id, actor:, record:)
    return false if id.blank?

    choice_scope(rule, actor:, record:).where(id: id.to_i).exists?
  end

  def self.search_choices(rule, actor:, record:, q: nil, exclude_ids: [], limit: CHOICE_LIMIT)
    target = Organizations::Model.find_by(id: rule[:related_model_id])
    return none unless target&.live?

    klass = self.for(target)
    scope = choice_scope(rule, actor:, record:)
    scope = scope.where.not(id: exclude_ids) if Array(exclude_ids).any?
    klass.filter_choice_query(scope, q).order(:id).limit(limit)
  end

  def self.linked_choices(rule, actor:, record:, q: nil, limit: CHOICE_LIMIT)
    return none unless record&.persisted?

    if junction_has_extras?(rule)
      return extra_link_choices(rule, actor:, record:, q:, limit:)
    end

    columns = junction_columns(rule)
    return none if columns.empty?

    this_col, other_col = columns
    junction = Organizations::Model.find_by(id: rule[:junction_model_id])
    return none unless junction&.live?

    target = Organizations::Model.find_by(id: rule[:related_model_id])
    return none unless target&.live?

    klass = self.for(target)
    ids = self.for(junction).where(this_col => record.id).select(other_col)
    klass.filter_choice_query(
      klass.visible_to(actor, target, action: :read).where(id: ids),
      q
    ).order(:id).limit(limit)
  end

  def self.link_counts_for(records, rule, actor:)
    ids = Array(records).map(&:id)
    return {} if ids.empty?

    columns = junction_columns(rule)
    return {} if columns.empty?

    this_col, = columns
    junction = Organizations::Model.find_by(id: rule[:junction_model_id])
    return {} unless junction&.live?

    self.for(junction)
      .visible_to(actor, junction, action: :read)
      .where(this_col => ids)
      .group(this_col)
      .count
      .transform_keys(&:to_i)
  end

  def self.inverse_choices(source, column, actor:, record:, q: nil, limit: CHOICE_LIMIT)
    return none unless record&.persisted?
    return none unless source&.live?

    klass = self.for(source)
    klass.filter_choice_query(
      klass.visible_to(actor, source, action: :read).where(column => record.id),
      q
    ).order(:id).limit(limit)
  end

  def self.choice_scope(rule, actor:, record:)
    target = Organizations::Model.find_by(id: rule[:related_model_id])
    return none unless target&.live?

    scope = self.for(target).visible_to(actor, target, action: :read)
    return scope unless rule[:cardinality] == "one_to_one"

    taken = where.not(rule[:column] => nil)
    taken = taken.where.not(id: record.id) if record&.persisted?
    current = record&.read_attribute(rule[:column])
    taken = taken.where.not(rule[:column] => current) if current.present?
    scope.where.not(id: taken.select(rule[:column]))
  end

  def self.filter_choice_query(scope, q)
    q = q.to_s.strip
    return scope if q.blank?

    table = quoted_table_name
    clauses = []
    binds = []
    if q.match?(/\A\d+\z/)
      clauses << "#{table}.id = ?"
      binds << q.to_i
    end
    Array(listing_catalog&.search).each do |column|
      clauses << "#{table}.#{connection.quote_column_name(column)} LIKE ?"
      binds << "%#{sanitize_sql_like(q)}%"
    end
    return scope.none if clauses.empty?

    scope.where(clauses.join(" OR "), *binds)
  end

  def self.extra_link_choices(rule, actor:, record:, q:, limit:)
    columns = junction_columns(rule)
    return none if columns.empty?

    junction = Organizations::Model.find_by(id: rule[:junction_model_id])
    return none unless junction&.live?

    klass = self.for(junction)
    klass.filter_choice_query(
      klass.visible_to(actor, junction, action: :read).where(columns.first => record.id),
      q
    ).order(:id).limit(limit)
  end
  private_class_method :extra_link_choices

  def self.junction_has_extras?(rule)
    junction = Organizations::Model.includes(:model_attributes, :junction_links).find_by(id: rule[:junction_model_id])
    return false unless junction

    endpoint_ids = junction.junction_endpoints.map(&:id)
    applied_persistable(junction).any? { |attribute| endpoint_ids.exclude?(attribute.id) }
  end

  def self.link_target_model(rule)
    id = junction_has_extras?(rule) ? rule[:junction_model_id] : rule[:related_model_id]
    Organizations::Model.find_by(id:)
  end

  # `junction`: the rule's junction model, already loaded with `model_attributes` and `junction_links`.
  def self.junction_columns(rule, junction = nil)
    junction ||= Organizations::Model.includes(:model_attributes, :junction_links).find_by(id: rule[:junction_model_id])
    return [] unless junction

    endpoints = junction.junction_endpoints
    this_end = endpoints.find { |attribute| attribute.related_model_id == schema_model_id }
    other_end = endpoints.find { |attribute| attribute != this_end }
    this_end, other_end = endpoints if this_end.blank? || other_end.blank?
    return [] unless this_end && other_end && this_end.column_name != other_end.column_name

    [ this_end.column_name, other_end.column_name ]
  end

  def self.load_catalog!(schema_model)
    self.table_name = schema_model.assigned_table_name
    self.schema_display_name = schema_model.name
    self.schema_model_id = schema_model.id
    reset_column_information
    columns_hash

    persistable = applied_persistable(schema_model)
    scalars = persistable.select { |attribute| SCALAR_KINDS.include?(attribute.kind) }
    relations = persistable.select { |attribute| relation_attribute?(attribute) }
    files = applied_files(schema_model)
    labels = persistable.to_h { |attribute| [ attribute.column_name, attribute.name ] }
    relations.each { |attribute| labels[attribute.identifier] = attribute.name }
    files.each { |attribute| labels[attribute.identifier] = attribute.name }
    links = applied_links(schema_model)
    links.each { |attribute| labels[attribute.identifier] = attribute.name }
    self.attribute_labels = labels
    self.catalog_rules = persistable.map { |attribute| rule_for(attribute) } + files.map { |attribute| rule_for(attribute) }
    self.link_rules = links.map { |attribute| rule_for(attribute) }
    self.unique_key_rules = applied_unique_keys(schema_model, persistable)

    associate_owner if owned_column?(schema_model)
    associate_relations(relations)
    associate_files(files)

    columns = [ "id", *scalars.map(&:column_name), *relations.map(&:column_name), *files.map(&:identifier), *links.map(&:identifier) ]
    columns << "owned_by" if owned_column?(schema_model)
    search = scalars.select { |attribute| attribute.kind.in?(%w[ text enumeration ]) }.map(&:column_name)
    sorts = [ "id", *scalars.map(&:column_name), *relations.map(&:column_name) ]
    relation_includes = relations.map(&:identifier).select { |name| reflect_on_association(name) }
    relation_includes << :owned_by if owned_column?(schema_model) && reflect_on_association(:owned_by)
    labels["owned_by"] = I18n.t("tenant_models.show.built_in.owned_by") if owned_column?(schema_model)
    listed_by columns:, types: listing_types(scalars, relations, files, links, schema_model),
              search:, equals: listing_equals(scalars), filters: listing_filters(scalars),
              sorts:, default_sort: "id", includes: relation_includes

    shown = [ "id", *scalars.map(&:column_name), *relations.map(&:column_name), *files.map(&:identifier) ]
    shown << "owned_by" if owned_column?(schema_model)
    shown_by(*shown)
    edited = scalars.map(&:column_name) + relations.map(&:column_name) + files.map(&:identifier)
    edited_by(*edited)
    created_with(*edited)
  end

  def replace_links!(rule, ids, actor:)
    columns = self.class.junction_columns(rule)
    return true if columns.empty? || self.class.junction_has_extras?(rule)

    this_col, = columns
    junction = Organizations::Model.find(rule[:junction_model_id])
    current = self.class.for(junction).where(this_col => id).pluck(columns.last)
    visible = allowed_link_ids(rule, actor:, ids: current)
    wanted = normalize_link_ids(ids) & allowed_link_ids(rule, actor:, ids: normalize_link_ids(ids))
    return false unless remove_links!(rule, visible - wanted, actor:)

    add_links!(rule, wanted - visible, actor:)
  end

  def add_links!(rule, ids, actor:)
    return true if self.class.junction_has_extras?(rule)

    context = link_context(rule)
    return true if context.blank?

    klass, this_col, other_col, junction = context
    ids = normalize_link_ids(ids) & allowed_link_ids(rule, actor:, ids: normalize_link_ids(ids))
    have = klass.where(this_col => id, other_col => ids).pluck(other_col)
    (ids - have).each do |other_id|
      row = klass.new(this_col => id, other_col => other_id)
      row.owned_by_id = actor.id if junction.owned? && row.has_attribute?(:owned_by_id)
      next if row.save

      row.errors.each { |error| errors.add(:base, error.full_message) }
      return false
    end
    true
  end

  def remove_links!(rule, ids, actor:)
    return true if self.class.junction_has_extras?(rule)

    context = link_context(rule)
    return true if context.blank?

    klass, this_col, other_col, = context
    ids = normalize_link_ids(ids) & allowed_link_ids(rule, actor:, ids: normalize_link_ids(ids))
    return true if ids.empty?

    klass.where(this_col => id, other_col => ids).find_each do |row|
      return false unless row.destroy
    end
    true
  end

  def persist_payload(raw, actor:, create:, relations: :silent, values: :form)
    payload, files, links, extras = self.class.extract_payload(raw)
    if extras.any? && relations == :strict
      extras.each { |rule| errors.add(:base, :invalid) }
      return false
    end
    return false unless assign_writable(payload, actor:, relations:, values:, defaults: create)

    assign_owner(actor) if create
    return false unless attach_files(files, json: values == :json)

    persisted = false
    self.class.transaction do
      saved = save
      saved = apply_links(links, actor:) if saved
      raise ActiveRecord::Rollback unless saved

      persisted = saved
    end
    persisted
  rescue ActiveRecord::RecordNotUnique => error
    add_unique_violation(error)
    false
  end

  def linked_ids(rule)
    columns = self.class.junction_columns(rule)
    return [] if columns.empty? || !persisted?

    this_col, other_col = columns
    junction = Organizations::Model.find_by(id: rule[:junction_model_id])
    return [] unless junction&.live?

    self.class.for(junction).where(this_col => id).pluck(other_col)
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

  def self.attachment_record_status(user, attachment)
    schema_model, record = entry_attachment(attachment)
    return :not_found unless schema_model && record

    project = Organizations::Project.where(id: schema_model.project_id).pick(:identifier)
    return :forbidden unless user.allow?(schema_model.identifier, :read, project:, scope: :own)
    return :ok if self.for(schema_model).visible_to(user, schema_model, action: :read).exists?(record.id)

    :not_found
  end
  private_class_method :attachment_record_status

  def self.entry_attachment(attachment)
    type = attachment.record_type.to_s
    return unless type.start_with?("Organizations::Model::Entry::")

    Organizations::Model.live.find_each do |schema_model|
      next if schema_model.physical_table_name.blank?

      klass = self.for(schema_model)
      next unless klass.name == type

      return [ schema_model, klass.find_by(id: attachment.record_id) ]
    end
    nil
  end
  private_class_method :entry_attachment

  def self.applied_persistable(schema_model)
    Organizations::ModelAttribute.where(model_id: schema_model.id).where.not(applied_at: nil).order(:position, :id).select(&:persistable_column?)
  end
  private_class_method :applied_persistable

  # Chaves aplicadas valem enquanto o índice existe, mesmo com a remoção já pedida.
  def self.applied_unique_keys(schema_model, persistable)
    by_id = persistable.index_by(&:id)
    Organizations::ModelUniqueKey.where(model_id: schema_model.id).where.not(applied_at: nil).order(:position, :id).filter_map do |key|
      members = key.attribute_ids.filter_map { |id| by_id[id] }
      next if members.size != key.attribute_ids.size

      { columns: members.map(&:column_name), labels: members.map(&:name) }
    end
  end
  private_class_method :applied_unique_keys

  def self.applied_links(schema_model)
    Organizations::ModelAttribute.where(model_id: schema_model.id, kind: "relation", cardinality: "n_to_n").where.not(applied_at: nil).order(:position, :id)
  end
  private_class_method :applied_links

  def self.applied_files(schema_model)
    Organizations::ModelAttribute.where(model_id: schema_model.id, kind: "file").where.not(applied_at: nil).order(:position, :id)
  end
  private_class_method :applied_files

  def self.rule_for(attribute)
    {
      column: attribute.column_name,
      identifier: attribute.identifier,
      kind: attribute.kind,
      required: attribute.applied_required?,
      unique: attribute.applied_unique?,
      enum_values: attribute.enum_value_names,
      enum_colors: attribute.enum_color_map,
      cardinality: attribute.applied_cardinality,
      related_model_id: attribute.related_model_id,
      junction_model_id: attribute.junction_model_id,
      default: attribute.accepts_default? ? attribute.default_value : nil
    }
  end
  private_class_method :rule_for

  def self.relation_attribute?(attribute)
    attribute.kind == "relation" && RELATION_CARDINALITIES.include?(attribute.cardinality)
  end
  private_class_method :relation_attribute?

  def self.relation_rule?(rule)
    rule[:kind] == "relation" && RELATION_CARDINALITIES.include?(rule[:cardinality])
  end
  private_class_method :relation_rule?

  def self.owned_column?(schema_model)
    schema_model.owned? && column_names.include?("owned_by_id")
  end
  private_class_method :owned_column?

  def self.listing_types(scalars, relations, files, links, schema_model)
    types = {}
    (scalars + relations + files).each do |attribute|
      rule = rule_for(attribute)
      types[rule[:column]] = rule
    end
    links.each do |attribute|
      types[attribute.identifier] = rule_for(attribute).merge(column: attribute.identifier)
    end
    if owned_column?(schema_model)
      types["owned_by"] = { kind: "relation", identifier: "owned_by", column: "owned_by" }
    end
    types
  end
  private_class_method :listing_types

  def self.listing_equals(scalars)
    [ "id", *scalars.filter_map { |attribute| attribute.column_name if attribute.kind == "integer" } ]
  end
  private_class_method :listing_equals

  def self.listing_filters(scalars)
    enumeration = scalars.find { |attribute| attribute.kind == "enumeration" && attribute.enum_value_names.any? }
    return { enumeration.column_name => enumeration.enum_value_names } if enumeration

    flag = scalars.find { |attribute| attribute.kind == "boolean" }
    return { flag.column_name => %w[ true false ] } if flag

    {}
  end
  private_class_method :listing_filters

  def self.associate_owner
    return if reflect_on_association(:owned_by)

    belongs_to :owned_by, class_name: "Organizations::User", optional: true, foreign_key: :owned_by_id
  end
  private_class_method :associate_owner

  def self.associate_relations(relations)
    relations.each do |attribute|
      next if reflect_on_association(attribute.identifier)

      related = Organizations::Model.find_by(id: attribute.related_model_id)
      next unless related&.live? && related.physical_table_name.present?

      belongs_to attribute.identifier.to_sym,
        class_name: self.for(related).name,
        foreign_key: attribute.column_name,
        optional: true
    end
  end
  private_class_method :associate_relations

  def self.associate_files(files)
    files.each do |attribute|
      name = attribute.identifier.to_sym
      next if reflect_on_attachment(name)

      has_one_attached name
    end
  end
  private_class_method :associate_files

  private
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

  def link_context(rule)
    columns = self.class.junction_columns(rule)
    return if columns.empty?

    junction = Organizations::Model.find_by(id: rule[:junction_model_id])
    return unless junction&.live?

    [ self.class.for(junction), columns.first, columns.last, junction ]
  end

  def normalize_link_ids(ids)
    Array(ids).map(&:to_i).uniq.reject(&:zero?)
  end

  def allowed_link_ids(rule, actor:, ids:)
    target = Organizations::Model.find_by(id: rule[:related_model_id])
    return [] unless target&.live?

    self.class.for(target).visible_to(actor, target, action: :read).where(id: ids).pluck(:id)
  end

  def assign_writable(payload, actor:, relations:, values:, defaults: false)
    payload = payload.stringify_keys
    %w[ id owned_by_id created_at updated_at ].each { |key| payload.delete(key) }

    attrs = {}
    self.class.catalog_rules.each do |rule|
      next if rule[:kind] == "file"

      key = writable_key(payload, rule)
      unless key
        attrs[rule[:column]] = rule[:default] if defaults && rule[:default]
        next
      end

      value = payload[key]
      if values == :json
        value = cast_json_value(rule, value)
        return false if errors.any?
      end

      if self.class.relation_param_names.include?(rule[:column])
        if value.nil? || value == ""
          attrs[rule[:column]] = nil
        elsif self.class.allows_relation_id?(rule, value, actor:, record: self)
          attrs[rule[:column]] = value
        elsif relations == :strict
          errors.add(rule[:column], :invalid)
          return false
        end
      else
        attrs[rule[:column]] = blank_as_null(rule, value)
      end
    end
    assign_attributes(attrs)
    errors.empty?
  end

  # Em campo único o vazio é NULL: o índice do banco não distingue `''` de outro `''` e a validação
  # da aplicação ignora o vazio, então os dois têm de concordar.
  def blank_as_null(rule, value)
    rule[:unique] && value == "" ? nil : value
  end

  def writable_key(payload, rule)
    ident = rule[:identifier].to_s
    column = rule[:column].to_s
    if payload.key?(ident)
      ident
    elsif payload.key?(column)
      column
    end
  end

  def cast_json_value(rule, value)
    return nil if value.nil? || (value == "" && !rule[:required])
    return value if value == ""

    case rule[:kind]
    when "boolean"
      return value if value == true || value == false

      errors.add(rule[:column], :invalid)
    when "integer"
      return value if value.is_a?(Integer)

      errors.add(rule[:column], :not_a_number)
    when "decimal"
      return value if value.is_a?(Numeric)
      return value if value.is_a?(String) && /\A-?\d+(\.\d+)?\z/.match?(value)

      errors.add(rule[:column], :not_a_number)
    when "text", "enumeration"
      return value if value.is_a?(String)

      errors.add(rule[:column], :invalid)
    when "date"
      return Date.iso8601(value) if value.is_a?(String)

      errors.add(rule[:column], :invalid)
    when "datetime"
      return Time.iso8601(value) if value.is_a?(String)

      errors.add(rule[:column], :invalid)
    when "relation"
      return value if value.is_a?(Integer)

      errors.add(rule[:column], :not_a_number)
    else
      value
    end
  rescue ArgumentError, TypeError
    errors.add(rule[:column], :invalid)
    nil
  end

  def assign_owner(actor)
    return unless has_attribute?(:owned_by_id)

    self.owned_by_id = actor.id
  end

  def attach_files(files, json: false)
    files.each do |name, upload|
      if upload.nil?
        public_send(name).purge if public_send(name).attached?
        next
      end
      if json
        blob = json_file_upload(name, upload)
        return false if errors.any? || blob.blank?

        public_send(name).attach(blob)
      else
        next if upload.blank?

        public_send(name).attach(upload)
      end
    end
    true
  end

  def json_file_upload(name, upload)
    unless upload.is_a?(Hash)
      errors.add(name, :invalid)
      return
    end

    data = upload.stringify_keys
    encoded = data["data"].to_s
    filename = data["filename"].to_s
    if encoded.blank? || filename.blank?
      errors.add(name, :invalid)
      return
    end

    bytes = Base64.strict_decode64(encoded)
    if bytes.bytesize > FILE_MAX_BYTES
      errors.add(name, :file_too_large)
      return
    end

    { io: StringIO.new(bytes), filename: filename, content_type: data["content_type"] }
  rescue ArgumentError
    errors.add(name, :invalid)
    nil
  end

  def apply_links(links, actor:)
    links.all? { |rule, changes| persist_link_changes(rule, changes, actor:) }
  end

  def persist_link_changes(rule, changes, actor:)
    if changes.key?(:replace)
      return replace_links!(rule, changes[:replace], actor:)
    end

    ok = true
    ok = remove_links!(rule, changes[:remove], actor:) if ok && changes.key?(:remove)
    ok = add_links!(rule, changes[:add], actor:) if ok && changes.key?(:add)
    ok
  end

  def catalog_values
    self.class.catalog_rules.each do |rule|
      next if rule[:kind] == "file"

      value = read_attribute(rule[:column])
      errors.add(rule[:column], :blank) if rule[:required] && rule[:kind] != "boolean" && value.blank?
      validate_kind(rule, value)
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

  def validate_kind(rule, value)
    case rule[:kind]
    when "integer"
      raw = read_attribute_before_type_cast(rule[:column])
      return if raw.blank?

      errors.add(rule[:column], :not_a_number) unless /\A-?\d+\z/.match?(raw.to_s.strip)
    when "decimal"
      raw = read_attribute_before_type_cast(rule[:column])
      return if raw.blank?

      errors.add(rule[:column], :not_a_number) unless /\A-?\d+(\.\d+)?\z/.match?(raw.to_s.strip)
    when "enumeration"
      return if value.blank?

      errors.add(rule[:column], :inclusion) unless rule[:enum_values].include?(value.to_s)
    end
  end

  def composite_keys
    self.class.unique_key_rules.each do |rule|
      next unless new_record? || rule[:columns].any? { |column| will_save_change_to_attribute?(column) }

      values = rule[:columns].map { |column| read_attribute(column) }
      next if values.any? { |value| value.nil? || value == "" }

      scope = self.class.where(rule[:columns].zip(values).to_h)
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

    scope = self.class.where(rule[:column] => value)
    scope = scope.where.not(id:) if persisted?
    errors.add(rule[:column], :taken) if scope.exists?
  end
end
