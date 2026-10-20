class Access::Setting < Tenancy::Record
  include Audit::Auditable

  audited trail: Organizations::AuditEvent

  validates :jwt_enabled, :basic_enabled, inclusion: { in: [ true, false ] }
  validate :at_least_one_scheme
  validate :single_row, on: :create

  def self.current
    first!
  end

  def self.ensure!
    create!(jwt_enabled: true, basic_enabled: true) unless exists?
  end

  def audit_label = self.class.model_name.human

  private
  def at_least_one_scheme
    return if jwt_enabled? || basic_enabled?

    errors.add(:base, :all_disabled)
  end

  def single_row
    errors.add(:base, :taken) if self.class.exists?
  end
end
