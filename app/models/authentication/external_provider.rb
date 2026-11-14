# The external sign-in provider's configuration (today only Google; ADR 0003, 0011), shared by the
# portal and the tenants. No table: only where the credentials come from and where OmniAuth answers.
# Named after the capability, not the provider (docs/reference/rails.md).
class Authentication::ExternalProvider
  PROVIDER = "google_oauth2"
  SIMULATED_CREDENTIALS = { client_id: "simulated.apps.googleusercontent.com", client_secret: "simulated" }.freeze

  class << self
    # Without credentials the provider does not exist: no button, no routes, no middleware.
    def credentials
      credentials = Rails.application.credentials.google || {}
      client_id = credentials[:client_id].presence || ENV["GOOGLE_CLIENT_ID"].presence
      client_secret = credentials[:client_secret].presence || ENV["GOOGLE_CLIENT_SECRET"].presence
      return { client_id:, client_secret: } if client_id && client_secret

      SIMULATED_CREDENTIALS if simulate?
    end

    # Development only: shows the "Continue with Google" button without real credentials. The
    # click reaches Google with a fake client and fails there. Off with GOOGLE_SIMULATE=0; never
    # on in test or production.
    def simulate?
      Rails.env.development? && ENV["GOOGLE_SIMULATE"] != "0"
    end

    def configured?
      credentials.present?
    end

    def authorization_path(provider = PROVIDER)
      "#{OmniAuth.config.path_prefix}/#{provider}"
    end
  end
end
