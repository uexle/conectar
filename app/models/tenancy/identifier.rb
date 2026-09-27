# Shared identifier rules for every tenanted model that has an +identifier+ column.
#
# - Strips whitespace before validation.
# - +protect_identifiers+ reserves names: they cannot be created, renamed, or
#   destroyed through ordinary saves. Seeds use +provision_identifier!+.
module Tenancy::Identifier
  extend ActiveSupport::Concern

  included do
    class_attribute :protected_identifiers, instance_accessor: false, default: [].freeze

    attr_accessor :allow_protected_identifier

    before_validation :strip_identifier, if: :identifier_column?
    validate :identifier_respects_protection, if: :identifier_column?
    before_destroy :abort_protected_identifier_destroy, if: :identifier_column?
  end

  class_methods do
    def protect_identifiers(*names)
      self.protected_identifiers = names.flatten.map(&:to_s).freeze
    end

    def provision_identifier!(identifier)
      find_by(identifier: identifier) || begin
        record = new(identifier: identifier)
        record.allow_protected_identifier = true if protected_identifiers.include?(identifier.to_s)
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
    self.identifier = identifier.to_s.strip
  end

  def identifier_respects_protection
    names = self.class.protected_identifiers
    return if names.empty?
    return if allow_protected_identifier

    if new_record?
      errors.add(:identifier, :protected) if names.include?(identifier)
      return
    end

    return unless will_save_change_to_identifier?
    return unless names.include?(identifier_in_database) || names.include?(identifier)

    errors.add(:identifier, :protected)
  end

  def abort_protected_identifier_destroy
    return unless protected_record?

    errors.add(:base, :protected)
    throw :abort
  end
end
