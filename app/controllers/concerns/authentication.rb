module Authentication
  extend ActiveSupport::Concern

  include Authentication::Auditing

  included do
    before_action :require_authentication
    helper_method :authenticated?
  end

  class_methods do
    def allow_unauthenticated_access(**options)
      skip_before_action :require_authentication, **options
    end

    def redirect_authenticated_users(**options)
      before_action :redirect_authenticated_user, **options
    end
  end

  private
  def authenticated?
    resume_session
  end

  def redirect_authenticated_user
    redirect_to authenticated_root_url if authenticated?
  end

  def require_authentication
    resume_session || request_authentication
  end

  def resume_session
    Current.session ||= find_session_by_cookie
    Current.session&.record_activity!
    Current.session
  end

  def find_session_by_cookie
    token = cookies.signed[:session_token]
    return if token.blank?

    session = session_class.live_from_signed_id(token)
    cookies.delete(:session_token) unless session
    session
  end


  def request_authentication
    session[:return_to_after_authenticating] = request.url
    redirect_to unauthenticated_url
  end

  def after_authentication_url
    session.delete(:return_to_after_authenticating) || authenticated_root_url
  end

  # `recent: false` opens the session without the credit of a fresh sign-in (a sensitive action
  # right after asks for a password or code), as the signed handoff does.
  def start_new_session_for(user, method: :password, recent: true)
    attributes = { user_agent: request.user_agent, ip_address: request.remote_ip }
    if method == :handoff || !recent
      attributes[:authenticated_at] = Authentication::SessionLifecycle::RECENT_AUTHENTICATION_WINDOW.ago
    end

    user.sessions.create!(attributes).tap do |auth_session|
      Current.session = auth_session
      audit_authentication("session.signed_in", auditable: user, metadata: { method: })
      cookies.signed.permanent[:session_token] = {
        value: auth_session.session_token,
        httponly: true,
        same_site: :lax,
        secure: Rails.env.production?
      }
    end
  end

  def session_allowed?(_user)
    true
  end

  def terminate_session(audit: true)
    audit_authentication("session.signed_out", auditable: audit_trail.current_actor) if audit
    Current.session.destroy
    cookies.delete(:session_token)
  end

  def session_class
    raise NotImplementedError, "#{self.class} must define #session_class"
  end

  def unauthenticated_url
    raise NotImplementedError, "#{self.class} must define #unauthenticated_url"
  end

  def authenticated_root_url
    raise NotImplementedError, "#{self.class} must define #authenticated_root_url"
  end
end
