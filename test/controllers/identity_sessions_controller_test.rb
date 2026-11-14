require "test_helper"

class IdentitySessionsControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper
  include GoogleTestHelper

  setup do
    configure_google
    @user = platform_users(:one)
    @user.update_column(:email_verified_at, Time.current)
  end

  test "an existing identity signs in as its user through a new session" do
    @user.identities.create!(provider: "google_oauth2", uid: "sub-1")
    mock_google(sub: "sub-1", email: "someone-else@example.com")

    assert_difference -> { @user.sessions.count }, 1 do
      google_callback
    end

    assert_redirected_to dashboard_url
    assert cookies[:session_token]
    assert_no_match(/domain=/i, headers["Set-Cookie"].to_s)
  end

  test "an unknown verified email creates a verified account without a password" do
    mock_google(sub: "sub-9", email: "new@example.com", given_name: "Grace", family_name: "Hopper")

    assert_difference [ -> { Platform::User.count }, -> { Platform::Identity.count }, -> { Platform::Session.count } ], 1 do
      google_callback
    end

    user = Platform::User.find_by!(email: "new@example.com")
    assert_redirected_to dashboard_url
    assert user.email_verified?
    assert_not user.password_set?
    assert_equal "Grace Hopper", user.name
    assert_equal "sub-9", user.identities.sole.uid
  end

  test "a verified local account and a verified Google email link, sign in and send a notice" do
    mock_google(sub: "sub-1", email: @user.email)

    assert_enqueued_email_with IdentityMailer, :connected, args: [ @user ] do
      assert_difference -> { @user.identities.count }, 1 do
        google_callback
      end
    end

    assert_redirected_to dashboard_url
    assert cookies[:session_token]
  end

  test "linking sends no notice when mail is not configured" do
    mock_google(sub: "sub-1", email: @user.email)

    with_mail_unconfigured do
      assert_no_enqueued_emails do
        assert_difference -> { @user.identities.count }, 1 do
          google_callback
        end
      end
    end

    assert_redirected_to dashboard_url
  end

  test "the notice carries no code and no secret" do
    mock_google(sub: "sub-1", email: @user.email)
    perform_enqueued_jobs { google_callback }

    mail = ActionMailer::Base.deliveries.last
    assert_equal [ @user.email ], mail.to
    assert_no_match(/\d{6}|sub-1|https?:/, mail.text_part.body.to_s)
  end

  test "an unverified local account is refused with the generic message" do
    @user.update_column(:email_verified_at, nil)
    mock_google(sub: "sub-1", email: @user.email)

    assert_no_difference [ -> { Platform::Identity.count }, -> { Platform::Session.count } ] do
      google_callback
    end

    assert_redirected_to login_url
    assert_nil cookies[:session_token]
    assert_equal "We could not sign you in with Google. Sign in another way and connect Google in Account", flash[:alert]
  end

  test "an unverified Google email is refused, with or without an account" do
    [ @user.email, "new@example.com" ].each do |email|
      mock_google(sub: "sub-1", email: email, email_verified: false)
      assert_no_difference [ -> { Platform::Identity.count }, -> { Platform::User.count }, -> { Platform::Session.count } ] do
        google_callback
      end
      assert_redirected_to login_url
    end
  end

  test "a missing email_verified is refused like a false one" do
    mock_google(sub: "sub-1", email: @user.email, email_verified: nil)

    assert_no_difference -> { Platform::Identity.count } do
      google_callback
    end
    assert_redirected_to login_url
  end

  test "claims that do not match the uid are refused" do
    mock_google(sub: "sub-1", email: @user.email, id_info: { sub: "sub-2" })

    google_callback

    assert_redirected_to login_url
    assert_equal "We could not sign you in with Google. Try again or use another method", flash[:alert]
    assert_nil cookies[:session_token]
  end

  test "the full round trip goes through POST and the callback" do
    mock_google(sub: "sub-1", email: @user.email)

    post "/auth/google_oauth2"
    assert_redirected_to "http://conectar.localhost/auth/google_oauth2/callback"
    follow_redirect!

    assert_redirected_to dashboard_url
  end

  test "a provider failure redirects to the login with one generic message" do
    OmniAuth.config.mock_auth[:google_oauth2] = :access_denied

    google_callback
    assert_redirected_to "/auth/failure"
    follow_redirect!

    assert_redirected_to login_url
    assert_equal "We could not sign you in with Google. Try again or use another method", flash[:alert]
    assert_nil cookies[:session_token]
  end

  test "the request phase is POST only" do
    get "/auth/google_oauth2"

    assert_response :not_found
  end

  test "the request phase needs the CSRF token" do
    mock_google(sub: "sub-1", email: @user.email)
    ActionController::Base.allow_forgery_protection = true

    post "/auth/google_oauth2"
    assert_redirected_to "/auth/failure"

    get login_url
    token = css_select("form[action='/auth/google_oauth2'] input[name=authenticity_token]").first["value"]
    post "/auth/google_oauth2", params: { authenticity_token: token }
    assert_redirected_to "http://conectar.localhost/auth/google_oauth2/callback"
  ensure
    ActionController::Base.allow_forgery_protection = false
  end

  test "a callback with a wrong or missing state is refused before any token request" do
    OmniAuth.config.test_mode = false

    post "/auth/google_oauth2"
    assert_response :redirect
    assert_match %r{\Ahttps://accounts\.google\.com/o/oauth2/auth\?}, response.location
    query = Rack::Utils.parse_query(URI(response.location).query)
    assert query["state"].present?
    assert_equal "S256", query["code_challenge_method"]
    assert query["code_challenge"].present?
    assert_equal "openid email profile", query["scope"]
    assert_equal "http://conectar.localhost/auth/google_oauth2/callback", query["redirect_uri"]

    get "/auth/google_oauth2/callback", params: { code: "stolen", state: "forged" }
    assert_redirected_to "/auth/failure"
    assert_nil cookies[:session_token]

    get "/auth/google_oauth2/callback", params: { code: "stolen" }
    assert_redirected_to "/auth/failure"
  end

  test "the request phase ignores state, scope and redirect overrides" do
    OmniAuth.config.test_mode = false

    post "/auth/google_oauth2", params: { state: "chosen", scope: "https://example.com/admin", redirect_uri: "https://evil.example/cb" }

    query = Rack::Utils.parse_query(URI(response.location).query)
    assert_not_equal "chosen", query["state"]
    assert_equal "openid email profile", query["scope"]
    assert_equal "http://conectar.localhost/auth/google_oauth2/callback", query["redirect_uri"]
  end

  test "without credentials every path answers 404 and the button is hidden" do
    ENV.delete("GOOGLE_CLIENT_ID")
    ENV.delete("GOOGLE_CLIENT_SECRET")
    mock_google(sub: "sub-1", email: @user.email)

    post "/auth/google_oauth2"
    assert_response :not_found
    google_callback
    assert_response :not_found
    get "/auth/failure"
    assert_response :not_found

    get login_url
    assert_select "form[action='/auth/google_oauth2']", false
    get signup_url
    assert_select "form[action='/auth/google_oauth2']", false
  end

  test "the admin host does not answer the Google paths" do
    mock_google(sub: "sub-1", email: @user.email)
    host! "admin.conectar.localhost"

    post "/auth/google_oauth2"
    assert_response :not_found
    google_callback
    assert_response :not_found
    get staff_login_url
    assert_select "form[action='/auth/google_oauth2']", false
    assert_equal 0, Platform::Identity.count
  end

  test "the www host does not run the strategy" do
    host! "www.conectar.localhost"

    post "/auth/google_oauth2"

    assert_not_equal "https://accounts.google.com", response.location.to_s[%r{\Ahttps://[^/]+}]
  end

  test "the login and signup pages offer the button on the portal" do
    get login_url
    assert_select "form[action='/auth/google_oauth2'][method=post] button", text: "Continue with Google"

    get signup_url
    assert_select "form[action='/auth/google_oauth2'][method=post] button", text: "Continue with Google"
  end

  test "the button is also offered when sign up by code is unavailable" do
    with_mail_unconfigured do
      get signup_url
      assert_select "form[action='/auth/google_oauth2'] button", text: "Continue with Google"
    end
  end

  test "signing in while signed in connects instead, and needs a recent authentication" do
    sign_in_as @user
    Current.session.update_column(:authenticated_at, 20.minutes.ago)
    mock_google(sub: "sub-1", email: "other@example.com")

    assert_no_difference -> { Platform::Identity.count } do
      google_callback
    end

    assert_redirected_to new_account_reauthentication_url(return_to: account_path(section: "account-security", anchor: "account-security"), reason: :connect_google)
  end

  test "connecting while signed in links the subject, keeps the email, ends the other sessions and audits both" do
    sign_in_as @user
    other = @user.sessions.create!
    mock_google(sub: "sub-1", email: "other@example.com")

    assert_enqueued_email_with IdentityMailer, :connected, args: [ @user ] do
      assert_difference -> { @user.identities.count }, 1 do
        google_callback
      end
    end

    assert_redirected_to account_url(section: "account-security", anchor: "account-security")
    assert_equal "Google connected", flash[:notice]
    assert_equal "one@example.com", @user.reload.email
    assert_not Platform::Session.exists?(other.id)
    assert Platform::Session.exists?(Current.session.id)
    assert_equal [ [ "session.google_connected", { "provider" => "google_oauth2" } ], [ "session.revoked", { "count" => 1, "session_ids" => [ other.id ] } ] ],
      Platform::AuditEvent.where(action: %w[ session.google_connected session.revoked ]).order(:id).map { |event| [ event.action, event.metadata ] }
  end

  test "connecting a subject that belongs to another account is refused" do
    platform_users(:two).identities.create!(provider: "google_oauth2", uid: "sub-1")
    sign_in_as @user
    other = @user.sessions.create!
    mock_google(sub: "sub-1", email: @user.email)

    assert_no_difference -> { Platform::Identity.count } do
      google_callback
    end

    assert_redirected_to account_url(section: "account-security", anchor: "account-security")
    assert_equal "This Google account cannot be connected", flash[:alert]
    assert Platform::Session.exists?(other.id)
  end

  test "the return to a tenant raises on a purpose the registry does not know, before any redirect" do
    controller = IdentitySessionsController.new
    controller.set_request!(ActionDispatch::TestRequest.create)
    controller.set_response!(ActionDispatch::TestResponse.new)

    [ "link", nil ].each do |purpose|
      claims = { "purpose" => purpose, "slug" => "acme", "challenge" => Authentication::Handoff.challenge_for("v") }
      assert_raises(ArgumentError) { controller.send(:redirect_to_tenant, claims, proof: true) }
      assert_raises(ArgumentError) { controller.send(:redirect_to_tenant, claims) }
    end
    assert_nil controller.response.location
  end
end
