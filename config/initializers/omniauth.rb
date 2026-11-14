# Google sign-in at the apex only, for the portal and, by a signed intent, for the tenants (ADR 0003, 0011;
# docs/product/behavior.md). The strategy uses `state` and PKCE S256 and answers
# at the apex host and only while credentials exist (credentials `google.client_id` /
# `google.client_secret`, or GOOGLE_CLIENT_ID / GOOGLE_CLIENT_SECRET); everywhere else the paths
# are plain 404s from the router. The request phase is POST-only with the Rails CSRF token
# (omniauth-rails_csrf_protection).
OmniAuth.config.logger = Rails.logger
OmniAuth.config.allowed_request_methods = %i[ post ]
OmniAuth.config.failure_raise_out_environments = []
# Failures never carry provider detail to the browser: one generic page (IdentityFailuresController).
# A tenant's signed intent (ADR 0011) rides in the session, never in the URL, so the failure page can send
# the browser back to that tenant's login instead of the portal's.
OmniAuth.config.on_failure = ->(env) {
  session = env["rack.session"]
  params = env["omniauth.params"].presence || session&.[]("omniauth.params") || {}
  # Always written, so a failure without an intent never reuses an older one.
  session&.[]=("google_failed_intent", params["intent"].is_a?(String) ? params["intent"] : nil)
  Rack::Response.new(nil, 302, "Location" => "#{OmniAuth.config.path_prefix}/failure").finish
}
# The redirect URI must be the registered one: the public apex over https in production.
OmniAuth.config.full_host = ->(env) {
  Rails.env.production? ? "https://#{Tenancy::Host.apex}" : Rack::Request.new(env).base_url
}

# A router constraint cannot stop a Rack middleware, so a small gate decides per request whether
# the strategy sees it. Credentials are read per request (setup) and never stored in the stack.
omniauth_gate = Class.new do
  def initialize(app)
    @app = app
    @omniauth = Rack::Builder.new do
      use OmniAuth::Strategies::GoogleOauth2, nil, nil,
        scope: "openid,email,profile",
        access_type: "online",
        pkce: true,
        overridable_authorize_options: [],
        setup: ->(env) { env["omniauth.strategy"].options.merge!(Authentication::ExternalProvider.credentials) }
      run app
    end.to_app
  end

  def call(env)
    omniauth_request?(env) ? @omniauth.call(env) : @app.call(env)
  end

  private
  def omniauth_request?(env)
    return false unless env["PATH_INFO"].to_s.start_with?("#{OmniAuth.config.path_prefix}/")

    host = ActionDispatch::Request.new(env).host
    Tenancy::Host.kind(host) == :apex && !Tenancy::Host.www?(host) && Authentication::ExternalProvider.configured?
  end
end

Rails.application.config.middleware.use omniauth_gate
