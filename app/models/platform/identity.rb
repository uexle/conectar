# A sign-in provider account linked to a Platform::User. The key is the provider's stable subject
# (`sub`), never the email. The portal's accounts only: staff keep their own paths, and a tenant's users have their own links (Organizations::Identity).
class Platform::Identity < ApplicationRecord
  include Authentication::LinkedIdentity

  PROVIDERS = %w[ google_oauth2 ].freeze

  Result = Data.define(:user, :status)

  belongs_to :user, class_name: "Platform::User", foreign_key: :platform_user_id, inverse_of: :identities

  validates :provider, inclusion: { in: PROVIDERS }
  validates :provider, uniqueness: { scope: :platform_user_id }
  validates :uid, presence: true, uniqueness: { scope: :provider }

  class << self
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

    private
    def link(account, profile)
      identity = connect(account, provider: profile.provider, uid: profile.uid)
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
end
