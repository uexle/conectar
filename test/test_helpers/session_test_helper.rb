module SessionTestHelper
  def sign_in_as(platform_user)
    Current.session = platform_user.sessions.create!
    use_session_cookie(Current.session)
  end

  def use_session_cookie(session)
    ActionDispatch::TestRequest.create.cookie_jar.tap do |cookie_jar|
      cookie_jar.signed[:session_token] = session.signed_id
      cookies["session_token"] = cookie_jar[:session_token]
    end
  end

  def sign_out
    Current.session&.destroy!
    cookies.delete("session_token")
  end
end

ActiveSupport.on_load(:action_dispatch_integration_test) do
  include SessionTestHelper
end
