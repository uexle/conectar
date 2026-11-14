# A sign-in provider account linked to a user of this tenant (ADR 0011). The key is the provider's
# stable subject (`sub`), never the email, and it only means something here: the same `sub` in
# another tenant or in the portal is another link.
class Organizations::Identity < Tenancy::Record
  include Authentication::LinkedIdentity

  PROVIDER = "google_oauth2".freeze

  belongs_to :user, class_name: "Organizations::User", foreign_key: :organizations_user_id, inverse_of: :identities

  validates :provider, inclusion: { in: [ PROVIDER ] }
  validates :provider, uniqueness: { scope: :organizations_user_id }
  validates :uid, presence: true, uniqueness: { scope: :provider }

  # Another way in must remain, among the methods turned on here (Settings → Authentication): a
  # password, or a verified email that can receive a sign-in code.
  def disconnectable?
    methods = Organizations::Setting[:authentication]
    (methods.password_enabled && user.password_set?) ||
      (methods.email_code_enabled && user.email_verified? && ApplicationMailer.configured?)
  end

  class << self
    # Google sign-in in this tenant: credentials in the environment and the option on in /settings.
    def google_available?
      Authentication::ExternalProvider.configured? && Organizations::Setting[:authentication].google_enabled
    end

    # The local user for a Google sign-in, or nil. The link by `sub` comes first and keeps the
    # person whatever happens to the email at Google. Without one, the first link needs a verified
    # local account with the same email and `email_verified` as the boolean `true`. Nothing is
    # created besides the link; the caller opens the session in the same transaction.
    def resolve(sub:, email:, email_verified:)
      return if sub.blank?

      existing = find_by(provider: PROVIDER, uid: sub)
      return existing.user if existing
      return unless email_verified == true && email.present?

      account = Organizations::User.find_by(email: email.to_s)
      return unless account&.email_verified?

      account.identities.create!(provider: PROVIDER, uid: sub).user
    rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid
      nil
    end
  end
end
