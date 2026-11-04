module SessionTestHelper
  def sign_in_as(platform_user)
    Current.session = platform_user.sessions.create!
    use_session_cookie(Current.session)
  end

  def use_session_cookie(session)
    ActionDispatch::TestRequest.create.cookie_jar.tap do |cookie_jar|
      cookie_jar.signed[:session_token] = session.session_token
      cookies["session_token"] = cookie_jar[:session_token]
    end
  end

  # The cookie a member of tenant "other" holds, for a session id that tenant "acme" also has.
  def use_other_tenant_session_cookie
    provision_organization(platform_users(:two), "other")
    Tenancy::Record.with_tenant("acme") { Organizations::User.order(:id).first.sessions.create! }
    host! "acme.conectar.localhost"
    use_session_cookie(Tenancy::Record.with_tenant("other") { Organizations::User.order(:id).first.sessions.create! })
  end

  def sign_out
    Current.session&.destroy!
    cookies.delete("session_token")
  end
end

ActiveSupport.on_load(:action_dispatch_integration_test) do
  include SessionTestHelper
end
