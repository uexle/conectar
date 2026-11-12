Rails.application.configure do
  # Tenancy::Record is the tenanted connection. ApplicationRecord stays on primary.
  config.active_record_tenanted.connection_class = "Tenancy::Record"
  config.active_record_tenanted.tenanted_rails_records = false
  config.active_record_tenanted.tenant_resolver = ->(request) do
    slug = Tenancy::Host.tenant_slug(request.host)
    # Let the branded 404 render without opening a tenant database. Other formats and API
    # requests keep the original resolver, including its missing-database response.
    if Tenancy::HostConstraint.handoff_consumption?(request)
      # Only consumption is independent of the registry. TenantSelector still requires a local database.
      slug
    elsif slug && Tenancy::MissingEnvironmentConstraint.html_page?(request)
      Tenancy::HostConstraint.ready_tenant_slug(request)
    else
      slug
    end
  end
end
