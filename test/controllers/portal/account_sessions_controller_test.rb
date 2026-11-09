require "test_helper"

class Portal::AccountSessionsControllerTest < ActionDispatch::IntegrationTest
  include ActionCable::TestHelper

  setup do
    @user = platform_users(:one)
    @other = @user.sessions.create!(user_agent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15", ip_address: "203.0.113.7")
  end

  test "requires authentication" do
    delete account_session_url(@other)

    assert_redirected_to login_url
    assert Platform::Session.exists?(@other.id)
  end

  test "the account card lists live sessions, marks the current one and escapes the device" do
    @user.sessions.create!(user_agent: "<script>alert(1)</script>", ip_address: "198.51.100.2")
    @user.sessions.create!(created_at: 15.days.ago, last_seen_at: 1.hour.ago, ip_address: "192.0.2.99")
    @user.sessions.create!(last_seen_at: 8.days.ago, ip_address: "192.0.2.98")
    sign_in_as @user
    get account_url

    assert_response :success
    assert_select "#account-sessions h2", text: "Sessions"
    assert_select "#account-sessions form[action*='/account/sessions/']", count: 3
    assert_select "#account-sessions", text: /Safari on macOS.*203\.0\.113\.7/m
    assert_select "#account-sessions", text: /Unknown device/
    assert_select "#account-sessions .bg-ui-success + .sr-only", text: "This session", count: 1
    assert_select "#account-sessions script", false
    assert_no_match "alert(1)", response.body
    assert_no_match "192.0.2.99", response.body
    assert_no_match "192.0.2.98", response.body
    assert_select "#account-sessions form[action=?]", account_session_path(@other)
    assert_select "#account-sessions form[action=?]", account_other_sessions_path
  end

  test "revoking another session removes it and its cookie stops working" do
    sign_in_as @user

    assert_broadcast_on("action_cable/#{@user.to_gid_param}", type: "disconnect", reconnect: true) { delete account_session_url(@other) }

    assert_redirected_to account_url(section: "account-sessions", anchor: "account-sessions")
    assert_equal "Session ended", flash[:notice]
    assert_not Platform::Session.exists?(@other.id)

    use_session_cookie(@other)
    get account_url
    assert_redirected_to login_url
  end

  test "revoking the current session signs out" do
    sign_in_as @user
    current = Current.session

    delete account_session_url(current)

    assert_redirected_to login_url
    assert_not Platform::Session.exists?(current.id)
    assert Platform::Session.exists?(@other.id)
    get account_url
    assert_redirected_to login_url
  end

  test "a session of another user or an expired one is not found" do
    stranger = platform_users(:two).sessions.create!
    expired = @user.sessions.create!(last_seen_at: 8.days.ago)
    @user.update!(locale: "pt-BR")
    sign_in_as @user

    delete account_session_url(stranger)
    assert_response :not_found
    assert_select "aside#app-shell-sidebar"
    assert_select "main", count: 1
    assert_select "header nav[aria-label=Trilha] a", false
    assert_select "header nav[aria-label=Trilha] [aria-current=page]", text: "Não encontramos esta página"
    assert_select "main h1", text: "Não encontramos esta página"
    assert_select "main kbd", text: "⌘K"
    assert_select "main a[href=?]", dashboard_path, text: "Voltar ao início"
    delete account_session_url(expired)
    assert_response :not_found
    delete account_session_url(id: 0)
    assert_response :not_found

    assert Platform::Session.exists?(stranger.id)
  end

  test "staff has no sessions card" do
    host! "admin.conectar.localhost"
    sign_in_as platform_users(:staff)
    get staff_account_url

    assert_response :success
    assert_select "#account-password"
    assert_select "#account-sessions", false
  end

  test "a session id with a format suffix does not match" do
    sign_in_as @user

    assert_no_difference -> { Platform::Session.count } do
      delete "/dashboard/account/sessions/#{@other.id}.5"
    end
    assert_response :not_found
    assert Platform::Session.exists?(@other.id)
  end
end
