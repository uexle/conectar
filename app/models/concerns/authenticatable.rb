module Authenticatable
  extend ActiveSupport::Concern

  included do
    has_secure_password
    generates_token_for :password_reset, expires_in: 15.minutes
    normalizes :email, with: ->(e) { e.strip.downcase }
    after_update :revoke_html_sessions_after_password_change, if: :saved_change_to_password_digest?
  end

  private
  def revoke_html_sessions_after_password_change
    keep = Current.session
    if keep && sessions.exists?(id: keep.id)
      sessions.where.not(id: keep.id).destroy_all
    else
      sessions.destroy_all
    end
  end
end
