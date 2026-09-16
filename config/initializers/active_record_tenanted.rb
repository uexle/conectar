Rails.application.configure do
  # Tenancy::Record is the tenanted connection. ApplicationRecord stays on primary.
  config.active_record_tenanted.connection_class = "Tenancy::Record"
  config.active_record_tenanted.tenanted_rails_records = false
  config.active_record_tenanted.tenant_resolver = ->(request) { Tenancy::Host.tenant_slug(request.host) }
end
