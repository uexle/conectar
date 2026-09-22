module Authorization::Shield
  extend ActiveSupport::Concern

  included do
    validate :protected_identifier_stays, on: :update
    before_destroy :preserve_protected_record
  end

  def protected_record?
    self.class::PROTECTED_IDENTIFIERS.include?(identifier_in_database.presence || identifier)
  end

  private
  def protected_identifier_stays
    return unless protected_record?
    return unless will_save_change_to_identifier?

    errors.add(:identifier, :protected)
  end

  def preserve_protected_record
    return unless protected_record?

    errors.add(:base, :protected)
    throw :abort
  end
end
