# A sign-in provider account linked to a user: the portal's (Platform::Identity, ADR 0003) and a
# tenant's (Organizations::Identity, ADR 0011). Connecting and disconnecting are the same on both;
# how a visitor who is not signed in gets linked is each model's own.
module Authentication::LinkedIdentity
  extend ActiveSupport::Concern

  class_methods do
    # Links the subject to an account already signed in, whatever the provider says about the
    # email. The identity, or nil when the subject belongs to another account or the account
    # already has this provider.
    def connect(user, provider:, uid:)
      return if uid.blank?

      identity = user.identities.create(provider:, uid:)
      identity if identity.persisted?
    rescue ActiveRecord::RecordNotUnique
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
