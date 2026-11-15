class Organizations::ModelAttribute < Tenancy::Record
  include Enumeration
  include Junction
  include Shape

  KINDS = Organizations::AttributeKind.names.freeze
  CARDINALITIES = %w[ n_to_one one_to_one n_to_n ].freeze
  IDENTIFIER_FORMAT = /\A[a-z][a-z0-9_]{1,63}\z/
  RESERVED_IDENTIFIERS = %w[ id created_at updated_at owned_by_id ].freeze
  DEFAULT_KINDS = Organizations::AttributeKind.all.select(&:accepts_default?).map(&:name).freeze
  # Kinds whose values may go into the record history (an attachment or a link never does).
  HISTORY_VALUE_KINDS = (KINDS - %w[ file relation ]).freeze

  belongs_to :model, class_name: "Organizations::Model", inverse_of: :model_attributes
  belongs_to :related_model, class_name: "Organizations::Model", optional: true
  belongs_to :junction_model, class_name: "Organizations::Model", optional: true, inverse_of: :junction_links
  has_many :unique_key_members, class_name: "Organizations::ModelUniqueKeyMember", inverse_of: :model_attribute

  before_validation :assign_position, on: :create
  before_validation :assign_identifier
  before_validation :normalize_type_extras
  after_save :bump_catalog_version, if: :applied?
  # Antes da guarda das pontas do auxiliar (`Junction`): um atributo aplicado recusa como aplicado.
  before_destroy :keep_applied, prepend: true
  before_destroy :keep_unique_key_member

  normalizes :name, with: ->(name) { name.to_s.strip }
  normalizes :identifier, with: ->(identifier) { identifier.to_s.strip.downcase }
  normalizes :default_value, with: ->(value) { value.to_s.strip.presence }
  normalizes :backfill_value, with: ->(value) { value.to_s.strip.presence }

  validates :name, :identifier, :kind, presence: true
  validates :identifier, format: { with: IDENTIFIER_FORMAT }, uniqueness: { scope: :model_id }
  validates :kind, inclusion: { in: KINDS }
  validate :identifier_not_reserved
  validate :relation_configuration
  validate :default_value_allowed
  validate :backfill_value_allowed

  def accepts_default?
    DEFAULT_KINDS.include?(kind) && !unique?
  end

  def accepts_history_values? = HISTORY_VALUE_KINDS.include?(kind)

  def column_name
    kind == "relation" ? "#{identifier}_id" : identifier
  end

  def persistable_column?
    kind != "file" && !n_to_n?
  end

  def n_to_n?
    kind == "relation" && cardinality == "n_to_n"
  end

  private
  # Nome, valores de enumeração e padrão de um atributo aplicado valem sem publicação.
  def bump_catalog_version = model.bump_catalog_version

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
    # Metadado como o padrão: vale na hora, sem publicação (não entra em `desired_shape`).
    self.history_values = false unless accepts_history_values?
  end

  def identifier_not_reserved
    return if identifier.blank?
    return unless reserved_column?(identifier)

    errors.add(:identifier, :reserved)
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
    Organizations::AttributeKind.fetch(kind).literal_valid?(value, enum_values: enum_value_names)
  end

  def keep_applied
    return if applied_at.blank?
    return if destroyed_by_association

    errors.add(:base, :applied)
    throw :abort
  end

  def keep_unique_key_member
    return if destroyed_by_association
    return unless unique_key_members.exists?

    errors.add(:base, :unique_key_member)
    throw :abort
  end
end
