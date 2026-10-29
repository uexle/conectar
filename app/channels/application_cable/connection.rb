module ApplicationCable
  class Connection < ActionCable::Connection::Base
    identified_by :current_platform_user, :current_user

    # `super` (activerecord-tenanted) resolves the tenant of the host and rejects one that does not
    # exist. On a tenant host only its own session counts; elsewhere, the platform's.
    def connect
      super
      if current_tenant
        set_current_user || reject_unauthorized_connection
      else
        set_current_platform_user || reject_unauthorized_connection
      end
    end

    private
    def set_current_user
      Tenancy::Record.with_tenant(current_tenant) do
        self.current_user = Organizations::Session.live_from_signed_id(cookies.signed[:session_token])&.organizations_user
      end
    end

    def set_current_platform_user
      token = cookies.signed[:session_token]
      return if token.blank?

      session = Platform::Session.find_signed(token)
      return unless session

      self.current_platform_user = session.platform_user
    end
  end
end
