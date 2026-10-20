class Platform::AuditEvent < ApplicationRecord
  include Audit::Trail
end
