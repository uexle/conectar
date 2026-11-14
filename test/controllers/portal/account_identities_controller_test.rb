require "test_helper"

class Portal::AccountIdentitiesControllerTest < ActionDispatch::IntegrationTest
  include GoogleTestHelper

  setup do
    configure_google
    @user = platform_users(:one)
    @user.update_column(:email_verified_at, Time.current)
  end

  test "the card offers to connect, and asks to confirm the identity first when it is not recent" do
    sign_in_as @user
    get account_url

    assert_select "#account-google", text: /Google/
    assert_select "#account-google form[action='/auth/google_oauth2'] button", text: "Connect Google"

    Current.session.update_column(:authenticated_at, 20.minutes.ago)
    get account_url

    assert_select "#account-google form[action='/auth/google_oauth2']", false
    assert_select "#account-google a[href=?]", new_account_reauthentication_path(return_to: account_path(section: "account-security", anchor: "account-security"))
  end

  test "the card shows the connected account and offers to disconnect" do
    identity = @user.identities.create!(provider: "google_oauth2", uid: "sub-1")
    sign_in_as @user
    get account_url

    assert_select "#account-google", text: /Connected/
    assert_select "#account-google form[action=?] button", account_identity_path(identity), text: "Disconnect"
    assert_select "#account-google form[action='/auth/google_oauth2']", false
  end

  test "the card explains why the last way in cannot be removed" do
    user = Platform::User.create!(first_name: "G", last_name: "Only", email: "gonly@example.com")
    user.identities.create!(provider: "google_oauth2", uid: "sub-2")
    sign_in_as user
    get account_url

    assert_select "#account-google p", text: /set a password or verify your email/
  end

  test "the card is hidden without credentials" do
    ENV.delete("GOOGLE_CLIENT_ID")
    sign_in_as @user
    get account_url

    assert_select "#account-google", false
  end

  test "the staff and tenant accounts have no connected accounts card" do
    sign_in_as platform_users(:staff)
    host! "admin.conectar.localhost"
    get staff_account_url

    assert_select "#account-google", false
  end

  test "disconnect removes the identity, ends the other sessions and audits both" do
    identity = @user.identities.create!(provider: "google_oauth2", uid: "sub-1")
    sign_in_as @user
    other = @user.sessions.create!

    assert_difference -> { @user.identities.count }, -1 do
      delete account_identity_url(identity)
    end

    assert_redirected_to account_url(section: "account-security", anchor: "account-security")
    assert_equal "Google disconnected", flash[:notice]
    assert_not Platform::Session.exists?(other.id)
    assert Platform::Session.exists?(Current.session.id)
    assert_equal [ [ "session.google_disconnected", { "provider" => "google_oauth2" } ], [ "session.revoked", { "count" => 1, "session_ids" => [ other.id ] } ] ],
      Platform::AuditEvent.where(action: %w[ session.google_disconnected session.revoked ]).order(:id).map { |event| [ event.action, event.metadata ] }
  end

  test "disconnect needs a recent authentication" do
    identity = @user.identities.create!(provider: "google_oauth2", uid: "sub-1")
    sign_in_as @user
    Current.session.update_column(:authenticated_at, 20.minutes.ago)

    assert_no_difference -> { @user.identities.count } do
      delete account_identity_url(identity)
    end

    assert_redirected_to new_account_reauthentication_url(return_to: account_path(section: "account-security", anchor: "account-security"), reason: :disconnect_google)
  end

  test "disconnect refuses to remove the last way in" do
    user = Platform::User.create!(first_name: "G", last_name: "Only", email: "gonly@example.com")
    identity = user.identities.create!(provider: "google_oauth2", uid: "sub-2")
    sign_in_as user
    other = user.sessions.create!

    with_mail_unconfigured do
      assert_no_difference -> { user.identities.count } do
        delete account_identity_url(identity)
      end
    end

    assert_redirected_to account_url(section: "account-security", anchor: "account-security")
    assert_equal "Set a password or verify your email before disconnecting Google", flash[:alert]
    assert Platform::Session.exists?(other.id)
  end

  test "disconnect only touches the current user's identities" do
    foreign = platform_users(:two).identities.create!(provider: "google_oauth2", uid: "sub-2")
    sign_in_as @user

    assert_no_difference -> { Platform::Identity.count } do
      delete account_identity_url(foreign)
    end

    assert_response :not_found
  end

  test "disconnect requires authentication and credentials" do
    identity = @user.identities.create!(provider: "google_oauth2", uid: "sub-1")

    delete account_identity_url(identity)
    assert_redirected_to login_url

    ENV.delete("GOOGLE_CLIENT_ID")
    sign_in_as @user
    delete account_identity_url(identity)
    assert_response :not_found
  end
end
