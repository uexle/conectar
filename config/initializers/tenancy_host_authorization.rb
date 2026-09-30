# HostAuthorization runs before controllers. Align production allowlist with
# Tenancy::Host (apex + one slug-shaped label). Organization existence stays in
# Tenancy::HostConstraint — do not load platform_organizations here.
if Rails.env.production?
  apex = ENV.fetch("APP_HOST", "example.com")
  Rails.application.config.hosts.replace(Tenancy::Host.host_authorization_entries(apex:))
end
