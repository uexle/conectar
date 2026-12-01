# Browser clients from any origin read the tenant API (docs/product/behavior.md, API). Authentication
# travels in the Authorization header, so the policy never allows credentials (cookies).
#
# Rack::Cors answers every preflight itself, before the router, so a small gate passes it only the
# API of a provisioned tenant; every other request keeps the router's answer (404 on OPTIONS).
tenant_api_cors = Class.new do
  def initialize(app)
    @app = app
    @cors = Rack::Cors.new(app) do
      allow do
        origins "*"
        resource "/api/*",
          headers: %w[ Authorization Content-Type ],
          methods: %i[ get head post patch delete options ],
          expose: %w[ Retry-After ],
          credentials: false
      end
    end
  end

  def call(env)
    tenant_api_request?(env) ? @cors.call(env) : @app.call(env)
  end

  private
  def tenant_api_request?(env)
    return false unless env["HTTP_ORIGIN"] && env["PATH_INFO"].to_s.start_with?("/api/")

    Tenancy::HostConstraint.ready_tenant_slug(ActionDispatch::Request.new(env)).present?
  end
end

# After the Executor: the gate reads the platform database to find a provisioned tenant.
Rails.application.config.middleware.insert_after ActionDispatch::Executor, tenant_api_cors
