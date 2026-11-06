class Tenancy::MissingEnvironmentConstraint
  EXCLUDED_PATH = %r{\A/(?:api|assets|brand|rails/active_storage|up)(?:/|\z)}

  def self.html_page?(request)
    # Rails can route HEAD through GET. Keep HEAD on its original response path.
    return false unless request.request_method == "GET"
    return false if request.get_header("HTTP_UPGRADE").to_s.casecmp?("websocket")

    path = request.path.squeeze("/").delete_suffix("/")
    extension = File.extname(path)
    return false unless extension.in?([ "", ".html" ])

    endpoint = path.delete_suffix(extension)
    return false if endpoint.match?(EXCLUDED_PATH)

    cable_path = Rails.application.config.action_cable.mount_path
    return false if cable_path && (endpoint == cable_path || endpoint.start_with?("#{cable_path}/"))
    return true if extension == ".html"

    # Routing has yet to set the path format. Keep the probe out of the request's MIME cache.
    ActionDispatch::Request.new(request.env.dup).format.html?
  end

  def matches?(request)
    Tenancy::Host.tenant_address?(request.host) && self.class.html_page?(request) &&
      Tenancy::HostConstraint.ready_tenant_slug(request).nil?
  end
end
