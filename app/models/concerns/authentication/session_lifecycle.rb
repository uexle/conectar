module Authentication::SessionLifecycle
  extend ActiveSupport::Concern

  ABSOLUTE_TTL = 14.days
  IDLE_TTL = 7.days
  RECENT_AUTHENTICATION_WINDOW = 10.minutes
  USER_AGENT_LIMIT = 512

  included do
    before_create { self.last_seen_at ||= Time.current }
    before_create { self.authenticated_at ||= Time.current }
    # The header is client-supplied: keep only what the Sessions card can ever read.
    before_create { self.user_agent = user_agent&.first(USER_AGENT_LIMIT) }

    scope :live, -> { where("created_at > ? AND last_seen_at > ?", ABSOLUTE_TTL.ago, IDLE_TTL.ago) }
    scope :by_activity, -> { order(last_seen_at: :desc, id: :desc) }
  end

  class_methods do
    def live_from_signed_id(token)
      return if token.blank?

      session = find_signed(token)
      return unless session

      if session.expired?
        session.destroy
        return
      end

      session
    end
  end

  def expired?
    now = Time.current
    created_at <= now - ABSOLUTE_TTL || activity_at <= now - IDLE_TTL
  end

  def activity_at
    last_seen_at || created_at
  end

  # Sensitive actions without a current password to confirm ask for a fresh proof of identity
  # (password or email code): see Authentication::Reauthentication.
  def recently_authenticated?
    authenticated_at > RECENT_AUTHENTICATION_WINDOW.ago
  end

  def reauthenticate!
    update_column(:authenticated_at, Time.current)
  end

  def record_activity!
    now = Time.current
    return if last_seen_at && last_seen_at > now - 1.minute

    update_column(:last_seen_at, now)
  end
end
