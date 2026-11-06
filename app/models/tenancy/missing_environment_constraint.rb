class Tenancy::MissingEnvironmentConstraint
  EXCLUDED_PATH = %r{\A/(?:api|assets|brand|rails/active_storage|up)(?:/|\z)}

  def self.html_page?(request)
    request.get? &&
      request.path.chomp("/") != Rails.application.config.action_cable.mount_path &&
      !request.path.match?(EXCLUDED_PATH) &&
      File.extname(request.path).in?([ "", ".html" ]) &&
      request.format.html?
  end

  def matches?(request)
    Tenancy::Host.tenant_address?(request.host) && self.class.html_page?(request) &&
      Tenancy::HostConstraint.ready_tenant_slug(request).nil?
  end
end
