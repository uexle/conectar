class Organizations::ModelAttribute < Tenancy::Record
  KINDS = %w[ text integer decimal boolean date datetime enumeration file relation ].freeze
  CARDINALITIES = %w[ n_to_one one_to_one n_to_n ].freeze
  ENUM_COLORS = Formable::Catalog::ENUM_COLORS
  IDENTIFIER_FORMAT = /\A[a-z][a-z0-9_]{1,63}\z/
  RESERVED_IDENTIFIERS = %w[ id created_at updated_at owned_by_id ].freeze
  DEFAULT_KINDS = %w[ text integer decimal boolean date enumeration ].freeze
  APPLIED_SHAPE = %w[ identifier kind required unique related_model_id cardinality junction_model_id ].freeze
  # Depois de aplicado só se afrouxa: obrigatório → opcional, único → não único, 1:1 → N:1.
  RELAXABLE_SHAPE = %w[ required unique cardinality ].freeze

  attr_accessor :junction_name

  belongs_to :model, class_name: "Organizations::Model", inverse_of: :model_attributes
  belongs_to :related_model, class_name: "Organizations::Model", optional: true
  belongs_to :junction_model, class_name: "Organizations::Model", optional: true, inverse_of: :junction_links
  has_many :unique_key_members, class_name: "Organizations::ModelUniqueKeyMember", inverse_of: :model_attribute

  before_validation :assign_position, on: :create
  before_create :snapshot_applied_shape, if: -> { applied_at.present? && applied_shape.blank? }
  before_validation :assign_identifier
  before_validation :normalize_type_extras
  before_validation :drop_stale_backfill
  before_validation :apply_one_to_one_unique
  after_create :provision_junction
  after_save :bump_catalog_version, if: :applied?
  before_destroy :keep_applied
  before_destroy :keep_junction_endpoint
  before_destroy :keep_unique_key_member
  after_destroy :remove_draft_junction

  normalizes :name, with: ->(name) { name.to_s.strip }
  normalizes :identifier, with: ->(identifier) { identifier.to_s.strip.downcase }
  normalizes :default_value, with: ->(value) { value.to_s.strip.presence }
  normalizes :backfill_value, with: ->(value) { value.to_s.strip.presence }

  validates :name, :identifier, :kind, presence: true
  validates :identifier, format: { with: IDENTIFIER_FORMAT }, uniqueness: { scope: :model_id }
  validates :kind, inclusion: { in: KINDS }
  validate :identifier_not_reserved
  validate :applied_shape_stays
  validate :relation_configuration
  validate :enumeration_values
  validate :applied_enum_values_only_grow
  validate :default_value_allowed
  validate :backfill_value_allowed

  def accepts_default?
    DEFAULT_KINDS.include?(kind) && !unique?
  end

  def column_name
    kind == "relation" ? "#{identifier}_id" : identifier
  end

  def persistable_column?
    kind != "file" && !n_to_n?
  end

  # O que está na tabela: `applied_at` marca quando e `applied_shape` o que ficou aplicado. Sem
  # instantâneo (linha anterior à coluna, `applied_at` posto à mão) vale o estado actual.
  def applied?
    applied_at.present?
  end

  # Falta aplicar: nunca aplicado, ou o estado desejado já não é o que está na tabela.
  def unpublished?
    !applied? || shape_pending?
  end

  def shape_pending?
    applied_shape.present? && applied_shape != desired_shape
  end

  # O que está na tabela, não o que o editor já pede: o contrato (Entry, API) só muda na publicação.
  def applied_value(key)
    applied_shape.present? ? applied_shape[key] : attribute_in_database(key)
  end

  def applied_required? = applied_value("required") ? true : false
  def applied_unique? = applied_value("unique") ? true : false
  def applied_cardinality = applied_value("cardinality")

  def relaxable_required?
    applied? && applied_required? && !junction_endpoint?
  end

  # Opcional → obrigatório depois de publicado: a publicação confere os vazios e, se há, preenche.
  def tightenable_required?
    applied? && !applied_required? && !n_to_n?
  end

  # Preencher os vazios só vale para um valor escrito de um tipo que aceita padrão.
  def accepts_backfill?
    DEFAULT_KINDS.include?(kind)
  end

  def relaxable_unique?
    applied? && applied_unique? && !n_to_n? && applied_cardinality != "one_to_one"
  end

  # Opcional → único, ou N:1 → 1:1: a publicação confere os duplicados antes de criar o índice.
  def tightenable_unique?
    applied? && !applied_unique? && persistable_column?
  end

  def tightenable_cardinality?
    applied? && kind == "relation" && applied_cardinality == "n_to_one"
  end

  def relaxable_cardinality?
    applied? && kind == "relation" && applied_cardinality == "one_to_one"
  end

  def desired_shape
    { "required" => required?, "unique" => unique?, "cardinality" => cardinality }
  end

  def mark_applied!(time = Time.current)
    update_columns(applied_at: time, applied_shape: desired_shape, backfill_value: nil)
  end

  def n_to_n?
    kind == "relation" && cardinality == "n_to_n"
  end

  def enum_entries
    Array(enum_values).filter_map { |item| parse_enum_entry(item) }
  end

  def enum_value_names
    enum_entries.map { |entry| entry["value"] }
  end

  def enum_color_map
    enum_entries.to_h { |entry| [ entry["value"], entry["color"] ] }
  end

  def junction_endpoint?
    return false if id.blank?

    model&.junction_endpoints&.any? { |attribute| attribute.id == id }
  end

  private
  # Nome, valores de enumeração e padrão de um atributo aplicado valem sem publicação.
  def bump_catalog_version = model.bump_catalog_version

  def snapshot_applied_shape
    self.applied_shape = desired_shape
  end

  def assign_position
    return if model.blank?
    return if position.present? && position.positive?

    self.position = (model.model_attributes.maximum(:position) || 0) + 1
  end

  def assign_identifier
    return if persisted? && applied_at.present?
    return if name.blank?
    return if new_record? && identifier.present?
    return if persisted? && !will_save_change_to_name?

    self.identifier = Organizations::CatalogSlug.unique(
      Organizations::CatalogSlug.from(name, fallback: "field"),
      reserved: RESERVED_IDENTIFIERS,
      taken: ->(candidate) { identifier_taken?(candidate) || reserved_column?(candidate) }
    )
  end

  def identifier_taken?(candidate)
    return false if model_id.blank?

    siblings = self.class.where(model_id:, identifier: candidate)
    siblings = siblings.where.not(id:) if persisted?
    siblings.exists?
  end

  def reserved_column?(candidate)
    RESERVED_IDENTIFIERS.include?(candidate) ||
      (kind == "relation" && RESERVED_IDENTIFIERS.include?("#{candidate}_id"))
  end

  def normalize_type_extras
    unless kind == "relation"
      self.related_model_id = nil
      self.cardinality = nil
    end
    self.enum_values = kind == "enumeration" ? enum_entries : nil
    self.required = false if n_to_n?
  end

  # O preenchimento só tem sentido enquanto o pedido é opcional → obrigatório; desfeito o pedido, sai.
  def drop_stale_backfill
    self.backfill_value = nil unless required? && tightenable_required?
  end

  def apply_one_to_one_unique
    self.unique = true if kind == "relation" && cardinality == "one_to_one"
    self.unique = false if relaxing_to_many?
  end

  def tightening_to_one?
    persisted? && tightenable_cardinality? && cardinality == "one_to_one"
  end

  def relaxing_to_many?
    persisted? && applied? && kind == "relation" && applied_cardinality == "one_to_one" && cardinality == "n_to_one"
  end

  def identifier_not_reserved
    return if identifier.blank?
    return unless reserved_column?(identifier)

    errors.add(:identifier, :reserved)
  end

  def applied_shape_stays
    return if new_record? || applied_at.blank?

    (APPLIED_SHAPE - RELAXABLE_SHAPE).each do |attribute|
      next unless will_save_change_to_attribute?(attribute)

      errors.add(attribute, :immutable)
    end
    errors.add(:required, :immutable) if required? && !applied_required? && !tightenable_required?
    errors.add(:required, :immutable) if !required? && applied_required? && !relaxable_required?
    errors.add(:unique, :immutable) if unique? && !applied_unique? && !tightenable_unique?
    errors.add(:unique, :immutable) if !unique? && applied_unique? && !relaxable_unique? && !relaxing_to_many?
    errors.add(:cardinality, :immutable) if cardinality != applied_cardinality && !relaxing_to_many? && !tightening_to_one?
  end

  def relation_configuration
    return unless kind == "relation"

    errors.add(:cardinality, :blank) if cardinality.blank?
    errors.add(:cardinality, :inclusion) if cardinality.present? && CARDINALITIES.exclude?(cardinality)
    errors.add(:cardinality, :inclusion) if n_to_n? && model&.junction?
    if related_model.nil?
      errors.add(:related_model, :blank)
    elsif model.present? && related_model.project_id != model.project_id
      errors.add(:related_model, :different_project)
    elsif related_model.junction?
      errors.add(:related_model, :junction)
    end
  end

  def enumeration_values
    return unless kind == "enumeration"

    names = enum_value_names
    if names.empty?
      errors.add(:enum_values, :blank)
    elsif names.uniq.size != names.size
      errors.add(:enum_values, :taken)
    end
  end

  # Metadado: vale na hora para registros novos, sem publicação (não entra em `desired_shape`).
  def default_value_allowed
    return if default_value.blank?

    if DEFAULT_KINDS.exclude?(kind)
      errors.add(:default_value, :not_allowed)
    elsif unique?
      errors.add(:default_value, :unique_conflict)
    elsif !default_value_fits_kind?
      errors.add(:default_value, :invalid_for_kind)
    end
  end

  # Valor de preenchimento dos vazios: é do pedido de publicação, não do atributo (nunca vira padrão).
  def backfill_value_allowed
    return if backfill_value.blank?

    if !accepts_backfill?
      errors.add(:backfill_value, :not_allowed)
    elsif !value_fits_kind?(backfill_value)
      errors.add(:backfill_value, :invalid_for_kind)
    end
  end

  def default_value_fits_kind? = value_fits_kind?(default_value)

  def value_fits_kind?(value)
    case kind
    when "integer" then /\A-?\d+\z/.match?(value)
    when "decimal" then /\A-?\d+(\.\d+)?\z/.match?(value)
    when "boolean" then %w[ true false ].include?(value)
    when "date" then Date.iso8601(value) && true
    when "enumeration" then enum_value_names.include?(value)
    else true
    end
  rescue ArgumentError
    false
  end

  def applied_enum_values_only_grow
    return if new_record? || applied_at.blank? || kind != "enumeration"
    return unless will_save_change_to_enum_values?

    previous = Array(attribute_in_database("enum_values"))
    old_names = previous.filter_map { |item| parse_enum_entry(item)&.fetch("value") }
    return if enum_value_names.first(old_names.size) == old_names

    errors.add(:enum_values, :append_only)
  end

  def parse_enum_entry(item)
    if item.respond_to?(:to_unsafe_h) || item.is_a?(Hash)
      item = item.to_unsafe_h if item.respond_to?(:to_unsafe_h)
      item = item.stringify_keys
      value = item["value"].to_s.strip
      return if value.blank?

      { "value" => value, "color" => sanitize_enum_color(item["color"]) }
    else
      value = item.to_s.strip
      return if value.blank?

      { "value" => value, "color" => "ghost" }
    end
  end

  def sanitize_enum_color(color)
    color = color.to_s
    ENUM_COLORS.include?(color) ? color : "ghost"
  end

  def provision_junction
    return unless n_to_n? && junction_model_id.blank? && model.present? && related_model.present?

    name = junction_name.to_s.strip.presence || "#{model.name} #{related_model.name}"
    junction = model.project.models.create!(name:, junction: true, owned: model.owned?)
    taken = []
    [ model, related_model ].each do |target|
      identifier = Organizations::CatalogSlug.unique(
        Organizations::CatalogSlug.from(target.name, fallback: "model"),
        reserved: RESERVED_IDENTIFIERS,
        taken: ->(candidate) { taken.include?(candidate) || reserved_column?(candidate) || junction.model_attributes.exists?(identifier: candidate) }
      )
      taken << identifier
      junction.model_attributes.create!(
        name: target.name,
        identifier:,
        kind: "relation",
        cardinality: "n_to_one",
        related_model: target,
        required: true,
        unique: false
      )
    end
    unless model_id == related_model_id
      related_model.model_attributes.create!(
        name: model.name,
        kind: "relation",
        cardinality: "n_to_n",
        related_model: model,
        unique:,
        required: false,
        junction_model: junction,
        applied_at: Time.current
      )
    end
    update_columns(junction_model_id: junction.id)
  end

  def keep_applied
    return if applied_at.blank?
    return if destroyed_by_association

    errors.add(:base, :applied)
    throw :abort
  end

  def keep_junction_endpoint
    return if destroyed_by_association
    return unless junction_endpoint?

    errors.add(:base, :junction_endpoint)
    throw :abort
  end

  def keep_unique_key_member
    return if destroyed_by_association
    return unless unique_key_members.exists?

    errors.add(:base, :unique_key_member)
    throw :abort
  end

  def remove_draft_junction
    return unless n_to_n?
    return if junction_model_id.blank?

    junction = Organizations::Model.find_by(id: junction_model_id)
    return if junction.blank? || junction.published_at.present?

    junction.destroy
  end
end
