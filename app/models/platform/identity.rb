# A sign-in provider account linked to a Platform::User. The key is the provider's stable subject
# (`sub`), never the email. Only the portal has them: staff and tenant users keep their own paths.
class Platform::Identity < ApplicationRecord
  PROVIDERS = %w[ google_oauth2 ].freeze

  Result = Data.define(:user, :status)

  belongs_to :user, class_name: "Platform::User", foreign_key: :platform_user_id, inverse_of: :identities

  validates :provider, inclusion: { in: PROVIDERS }
  validates :provider, uniqueness: { scope: :platform_user_id }
  validates :uid, presence: true, uniqueness: { scope: :provider }

  SIMULATED_CREDENTIALS = { client_id: "simulated.apps.googleusercontent.com", client_secret: "simulated" }.freeze

  class << self
    # Without credentials the provider does not exist: no button, no routes, no middleware.
    def google_credentials
      credentials = Rails.application.credentials.google || {}
      client_id = credentials[:client_id].presence || ENV["GOOGLE_CLIENT_ID"].presence
      client_secret = credentials[:client_secret].presence || ENV["GOOGLE_CLIENT_SECRET"].presence
      return { client_id:, client_secret: } if client_id && client_secret

      SIMULATED_CREDENTIALS if simulate_google?
    end

    # Development only: shows the "Continue with Google" button without real credentials. The
    # click reaches Google with a fake client and fails there. Off with GOOGLE_SIMULATE=0; never
    # on in test or production.
    def simulate_google?
      Rails.env.development? && ENV["GOOGLE_SIMULATE"] != "0"
    end

    def google_configured?
      google_credentials.present?
    end

    def authorization_path(provider = "google_oauth2")
      "#{OmniAuth.config.path_prefix}/#{provider}"
    end

    # The callback decision for a visitor who is not signed in. Returns a Result (status
    # :existing, :created or :linked) or nil when the sign-in is refused; the caller shows one
    # generic message either way. Email only ever links two accounts when both ends are verified.
    def resolve(profile)
      identity = find_by(provider: profile.provider, uid: profile.uid)
      return Result.new(identity.user, :existing) if identity

      account = Platform::User.find_by(email: profile.email)
      if account
        link(account, profile) if account.email_verified? && profile.email_verified?
      elsif profile.email_verified?
        register(profile)
      end
    end

    # Links to an account that is already signed in. Returns the identity or nil when the
    # subject belongs to another account (or the account already has this provider).
    def connect(user, profile)
      identity = user.identities.create(provider: profile.provider, uid: profile.uid)
      identity if identity.persisted?
    rescue ActiveRecord::RecordNotUnique
      nil
    end

    private
    def link(account, profile)
      identity = connect(account, profile)
      Result.new(account, :linked) if identity
    end

    def register(profile)
      user = Platform::User.new(email: profile.email, first_name: profile.first_name, last_name: profile.last_name,
        email_verified_at: Time.current)
      transaction do
        user.save && user.identities.create!(provider: profile.provider, uid: profile.uid)
      end
      Result.new(user, :created) if user.persisted?
    rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid
      nil
    end
  end

  # Another way in must remain: a password, or a verified email that can receive a sign-in code.
  def disconnectable?
    user.password_set? || (user.email_verified? && ApplicationMailer.configured?)
  end

  def disconnect
    return destroy if disconnectable?

    errors.add(:base, :last_method)
    false
  end
end
