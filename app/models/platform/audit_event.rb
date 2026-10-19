class Platform::AuditEvent < ApplicationRecord
  include Audit::Event

  def self.current_actor = Current.platform_user
end
