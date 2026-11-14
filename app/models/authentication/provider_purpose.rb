# The purposes of a tenant's provider flow (Google, ADR 0011), the one place each is described: the
# origin of its proof (with the slug, the cryptographic purpose in Authentication::Handoff), the
# fields the proof carries (the `sub`, what the provider's profile says and what the intent brought),
# the tenant route the apex returns to, and, in the tenant, the browser verifier, the start and
# consumption limits (RateLimits::LIMITS) and the refusal event. A new signed flow starts here and
# in Authentication::ProofConsumption.
class Authentication::ProviderPurpose < Data.define(:name, :origin, :profile_fields, :intent_fields, :return_route,
  :verifier_cookie, :start_limit, :consume_limit, :rejection_event)
  SIGN_IN = new(name: "sign_in", origin: "google", profile_fields: %i[ email email_verified ], intent_fields: [],
    return_route: :consume_tenant_google_sign_in_url, verifier_cookie: :google_verifier,
    start_limit: :google_sign_in_start, consume_limit: :google_sign_in_consume, rejection_event: "session.google_rejected")
  # Connecting names the tenant session and user that asked, and no email: the link follows the `sub` alone.
  CONNECT = new(name: "connect", origin: "google_connect", profile_fields: [], intent_fields: %i[ session_id user_id ],
    return_route: :consume_tenant_account_google_url, verifier_cookie: :google_connect_verifier,
    start_limit: :google_connect_start, consume_limit: :google_connect_consume, rejection_event: "session.google_connect_rejected")
  SIGN_UP = new(name: "sign_up", origin: "google_sign_up", profile_fields: %i[ email email_verified first_name last_name ], intent_fields: [],
    return_route: :consume_tenant_google_sign_up_url, verifier_cookie: :google_sign_up_verifier,
    start_limit: :google_sign_up_start, consume_limit: :google_sign_up_consume, rejection_event: "session.google_sign_up_rejected")
  ALL = [ SIGN_IN, CONNECT, SIGN_UP ].index_by(&:name).freeze

  class << self
    # By the name an intent carries (a string). An unknown purpose raises.
    def fetch(name)
      ALL.fetch(name) { raise ArgumentError, "unknown provider purpose: #{name.inspect}" }
    end

    # The same, or nil: for what comes from outside, like the claims of an intent.
    def find(name) = ALL[name]
  end

  def proof_fields = [ :sub, *profile_fields, *intent_fields ]

  # The intent brings what this purpose asks of it, as integer ids.
  def intent_complete?(claims) = claims.values_at(*intent_fields.map(&:to_s)).all?(Integer)
end
