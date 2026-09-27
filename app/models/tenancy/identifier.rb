# Shared identifier rules for tenanted models that expose an +identifier+ column.
#
# Opt in with +has_identifier+. Random opaque tokens are assigned on create and are
# read-only afterward. +name+ (when present on the model) is the human label for
# lists and references. Seed records may reserve fixed identifiers via
# +protect_identifiers+ and create them with +provision_identifier!+.
module Tenancy::Identifier
  extend ActiveSupport::Concern

  IDENTIFIER_LENGTH = 12
  IDENTIFIER_FORMAT = /\A[a-z0-9]{#{IDENTIFIER_LENGTH}}\z/

  included do
    class_attribute :protected_identifiers, instance_accessor: false, default: [].freeze
    class_attribute :identifier_managed, instance_accessor: false, default: false

    attr_accessor :allow_protected_identifier
  end

  class_methods do
    def has_identifier
      return if identifier_managed

      self.identifier_managed = true

      before_validation :assign_generated_identifier, on: :create
      before_validation :strip_identifier
      validates :identifier, presence: true, uniqueness: true
      validate :identifier_format_or_protected
      validate :identifier_respects_protection
      before_destroy :abort_protected_identifier_destroy
    end

    def protect_identifiers(*names)
      self.protected_identifiers = names.flatten.map(&:to_s).freeze
    end

    def provision_identifier!(identifier, name: nil)
      find_by(identifier: identifier) || begin
        record = new
        record.allow_protected_identifier = true
        record.identifier = identifier
        record.name = name if name && record.has_attribute?(:name)
        record.save!
        record
      end
    end
  end

  def protected_record?
    return false unless identifier_column?
    return false if self.class.protected_identifiers.empty?

    self.class.protected_identifiers.include?(identifier_in_database.presence || identifier)
  end

  private
  def identifier_column?
    has_attribute?(:identifier)
  end

  def strip_identifier
    return unless identifier_column?
    return if identifier.nil?

    self.identifier = identifier.to_s.strip
  end

  def assign_generated_identifier
    return unless identifier_column?
    return if identifier.present?

    self.identifier = generate_identifier
  end

  def generate_identifier
    loop do
      token = SecureRandom.base36(IDENTIFIER_LENGTH)
      break token unless self.class.exists?(identifier: token)
    end
  end

  def identifier_format_or_protected
    return if identifier.blank?
    return if self.class.protected_identifiers.include?(identifier)
    return if identifier.match?(IDENTIFIER_FORMAT)

    errors.add(:identifier, :invalid)
  end

  def identifier_respects_protection
    return if allow_protected_identifier

    names = self.class.protected_identifiers

    if new_record?
      errors.add(:identifier, :protected) if names.include?(identifier)
      return
    end

    return unless will_save_change_to_identifier?

    errors.add(:identifier, :protected)
  end

  def abort_protected_identifier_destroy
    return unless protected_record?

    errors.add(:base, :protected)
    throw :abort
  end
end
