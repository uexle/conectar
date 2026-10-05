class Organizations::ModelAttribute < Tenancy::Record
  KINDS = %w[ text integer decimal boolean date datetime enumeration file relation ].freeze
  CARDINALITIES = %w[ n_to_one one_to_one ].freeze
  IDENTIFIER_FORMAT = /\A[a-z][a-z0-9_]{1,63}\z/
  RESERVED_IDENTIFIERS = %w[ id created_at updated_at owned_by_id ].freeze
  APPLIED_SHAPE = %w[ identifier kind required unique related_model_id cardinality ].freeze

  belongs_to :model, class_name: "Organizations::Model", inverse_of: :model_attributes
  belongs_to :related_model, class_name: "Organizations::Model", optional: true

  before_validation :assign_position, on: :create
  before_validation :normalize_type_extras
  before_validation :apply_one_to_one_unique
  before_destroy :keep_applied

  normalizes :name, with: ->(name) { name.to_s.strip }
  normalizes :identifier, with: ->(identifier) { identifier.to_s.strip.downcase }

  validates :name, :identifier, :kind, presence: true
  validates :identifier, format: { with: IDENTIFIER_FORMAT }, uniqueness: { scope: :model_id }
  validates :kind, inclusion: { in: KINDS }
  validate :identifier_not_reserved
  validate :applied_shape_stays
  validate :optional_when_model_published
  validate :relation_configuration
  validate :enumeration_values

  def column_name
    kind == "relation" ? "#{identifier}_id" : identifier
  end

  def persistable_column?
    kind != "file"
  end

  private
  def assign_position
    return if model.blank?
    return if position.present? && position.positive?

    self.position = (model.model_attributes.maximum(:position) || 0) + 1
  end

  def normalize_type_extras
    unless kind == "relation"
      self.related_model_id = nil
      self.cardinality = nil
    end
    self.enum_values = kind == "enumeration" ? enum_entries : nil
  end

  def apply_one_to_one_unique
    self.unique = true if kind == "relation" && cardinality == "one_to_one"
  end

  def identifier_not_reserved
    return if identifier.blank?
    reserved = RESERVED_IDENTIFIERS.include?(identifier)
    reserved ||= kind.present? && RESERVED_IDENTIFIERS.include?(column_name)
    return unless reserved

    errors.add(:identifier, :reserved)
  end

  def applied_shape_stays
    return if applied_at.blank?

    APPLIED_SHAPE.each do |attribute|
      next unless will_save_change_to_attribute?(attribute)

      errors.add(attribute, :immutable)
    end
  end

  def optional_when_model_published
    return if model.blank? || model.published_at.blank?
    return if applied_at.present?
    return unless required?

    errors.add(:required, :optional_after_publish)
  end

  def relation_configuration
    return unless kind == "relation"

    errors.add(:cardinality, :blank) if cardinality.blank?
    errors.add(:cardinality, :inclusion) if cardinality.present? && CARDINALITIES.exclude?(cardinality)
    if related_model.nil?
      errors.add(:related_model, :blank)
    elsif model.present? && related_model.project_id != model.project_id
      errors.add(:related_model, :different_project)
    end
  end

  def enumeration_values
    return unless kind == "enumeration"
    return if enum_entries.any?

    errors.add(:enum_values, :blank)
  end

  def enum_entries
    Array(enum_values).map { |value| value.to_s.strip }.reject(&:blank?)
  end

  def keep_applied
    return if applied_at.blank?
    return if destroyed_by_association

    errors.add(:base, :applied)
    throw :abort
  end
end
