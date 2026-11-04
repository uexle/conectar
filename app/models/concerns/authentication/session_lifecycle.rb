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
    # After the commit: a client that reconnects right away must find the session gone.
    after_destroy_commit :disconnect_cable

    scope :live, -> { where("created_at > ? AND last_seen_at > ?", ABSOLUTE_TTL.ago, IDLE_TTL.ago) }
    scope :by_activity, -> { order(last_seen_at: :desc, id: :desc) }
  end

  class_methods do
    def live_from_signed_id(token)
      return if token.blank?

      session = find_signed(token, purpose: session_token_purpose(Tenancy::Record.current_tenant))
      return unless session

      if session.expired?
        session.destroy
        return
      end

      session
    end

    # Tenant ids restart at 1 in every database, and the class name is the same in all of them:
    # a tenant's token names its tenant, so it resumes nothing on another tenant's host.
    def session_token_purpose(tenant)
      "tenant:#{tenant}" if self < Tenancy::Record
    end
  end

  # The value of the `session_token` cookie.
  def session_token
    signed_id(purpose: self.class.session_token_purpose(try(:tenant)))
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

  private
  # A connection knows its user, not its Session: every one of the user's goes, and those of the
  # sessions still alive reconnect on their own with the cookie they hold.
  def disconnect_cable
    ActionCable.server.remote_connections.where(cable_identifiers).disconnect
  end
end
