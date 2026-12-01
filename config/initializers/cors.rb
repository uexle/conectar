# Route constraints run after middleware. Pass only the tenant API to Rack::Cors,
# which can answer preflights before they reach the router.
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
    return @app.call(env) unless env["HTTP_ORIGIN"] && env["PATH_INFO"].start_with?("/api/")

    request = ActionDispatch::Request.new(env)
    if Tenancy::HostConstraint.ready_tenant_slug(request)
      @cors.call(env)
    else
      @app.call(env)
    end
  end
end

Rails.application.config.middleware.insert_after ActionDispatch::Executor, tenant_api_cors
