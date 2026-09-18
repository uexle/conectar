module ApplicationCable
  class Connection < ActionCable::Connection::Base
    identified_by :current_platform_user

    def connect
      set_current_platform_user || reject_unauthorized_connection
    end

    private
    def set_current_platform_user
      token = cookies.signed[:session_token]
      return if token.blank?

      session = Platform::Session.find_signed(token)
      return unless session

      self.current_platform_user = session.platform_user
    end
  end
end
