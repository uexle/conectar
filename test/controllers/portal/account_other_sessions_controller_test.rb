require "test_helper"

class Portal::AccountOtherSessionsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = platform_users(:one)
    @other = @user.sessions.create!
    @user.sessions.create!
    @stranger = platform_users(:two).sessions.create!
  end

  test "requires authentication" do
    delete account_other_sessions_url

    assert_redirected_to login_url
    assert Platform::Session.exists?(@other.id)
  end

  test "ends every other session of the user and keeps the current one" do
    sign_in_as @user
    current = Current.session

    delete account_other_sessions_url

    assert_redirected_to account_url(section: "account-sessions", anchor: "account-sessions")
    assert_equal "Sessions ended", flash[:notice]
    assert_equal [ current.id ], @user.sessions.pluck(:id)
    assert Platform::Session.exists?(@stranger.id)
    get account_url
    assert_response :success
  end

  test "asks for a recent authentication first" do
    sign_in_as @user
    Current.session.update_column(:authenticated_at, 11.minutes.ago)

    delete account_other_sessions_url

    assert_redirected_to new_account_reauthentication_url(return_to: account_path(section: "account-sessions", anchor: "account-sessions"), reason: :other_sessions)
    assert Platform::Session.exists?(@other.id)
  end
end
