require "test_helper"

class Platform::IdentityTest < ActiveSupport::TestCase
  include MailTestHelper

  setup do
    @user = platform_users(:one)
    @user.update_column(:email_verified_at, Time.current)
  end

  def profile(sub: "sub-1", email: @user.email, verified: true)
    Platform::Identity::Profile.from(OmniAuth::AuthHash.new(
      provider: "google_oauth2", uid: sub,
      extra: { id_info: { sub:, email:, email_verified: verified, given_name: "Ada", family_name: "Lovelace" } }
    ))
  end

  test "development simulates Google without credentials; test and production never do" do
    assert_not Platform::Identity.google_configured?
    with_rails_env("development") do
      assert Platform::Identity.google_configured?
      ENV["GOOGLE_SIMULATE"] = "0"
      assert_not Platform::Identity.google_configured?
    end
    with_rails_env("production") { assert_not Platform::Identity.google_configured? }
  ensure
    ENV.delete("GOOGLE_SIMULATE")
  end

  test "provider and uid are unique, in the model and in the table" do
    @user.identities.create!(provider: "google_oauth2", uid: "sub-1")

    duplicate = platform_users(:two).identities.build(provider: "google_oauth2", uid: "sub-1")
    assert_not duplicate.valid?
    assert_raises(ActiveRecord::RecordNotUnique) { duplicate.save!(validate: false) }
  end

  test "an account has one identity per provider" do
    @user.identities.create!(provider: "google_oauth2", uid: "sub-1")

    assert_not @user.identities.build(provider: "google_oauth2", uid: "sub-2").valid?
  end

  test "rejects an unknown provider" do
    assert_not @user.identities.build(provider: "other", uid: "x").valid?
  end

  test "is removed with its user" do
    @user.identities.create!(provider: "google_oauth2", uid: "sub-1")

    assert_difference -> { Platform::Identity.count }, -1 do
      @user.sessions.destroy_all
      @user.destroy
    end
  end

  test "an existing identity signs in as its user whatever the email says" do
    @user.identities.create!(provider: "google_oauth2", uid: "sub-1")

    result = Platform::Identity.resolve(profile(email: "changed@example.com", verified: false))

    assert_equal [ @user, :existing ], [ result.user, result.status ]
  end

  test "a verified local account and a verified Google email link" do
    result = nil
    assert_difference -> { Platform::Identity.count }, 1 do
      result = Platform::Identity.resolve(profile)
    end

    assert_equal [ @user, :linked ], [ result.user, result.status ]
  end

  test "an unverified local account is never linked by email" do
    @user.update_column(:email_verified_at, nil)

    assert_no_difference -> { Platform::Identity.count } do
      assert_nil Platform::Identity.resolve(profile)
    end
  end

  test "an unverified Google email is never linked by email" do
    assert_no_difference -> { Platform::Identity.count } do
      assert_nil Platform::Identity.resolve(profile(verified: false))
    end
  end

  test "a new verified email creates a verified account without a password" do
    result = nil
    assert_difference [ -> { Platform::User.count }, -> { Platform::Identity.count } ], 1 do
      result = Platform::Identity.resolve(profile(sub: "sub-9", email: "new@example.com"))
    end

    user = result.user
    assert_equal :created, result.status
    assert_equal [ "new@example.com", "Ada", "Lovelace" ], [ user.email, user.first_name, user.last_name ]
    assert user.email_verified?
    assert_not user.password_set?
    assert_includes user.groups, Platform::Group.default
  end

  test "an unverified Google email does not create an account" do
    assert_no_difference [ -> { Platform::User.count }, -> { Platform::Identity.count } ] do
      assert_nil Platform::Identity.resolve(profile(sub: "sub-9", email: "new@example.com", verified: false))
    end
  end

  test "connect refuses a subject that belongs to another account" do
    platform_users(:two).identities.create!(provider: "google_oauth2", uid: "sub-1")

    assert_no_difference -> { Platform::Identity.count } do
      assert_nil Platform::Identity.connect(@user, profile)
    end
  end

  test "connect keeps the account email whatever the Google email is" do
    identity = Platform::Identity.connect(@user, profile(email: "other@example.com"))

    assert identity.persisted?
    assert_equal "one@example.com", @user.reload.email
  end

  test "a password keeps the last way in" do
    identity = @user.identities.create!(provider: "google_oauth2", uid: "sub-1")

    assert identity.disconnectable?
    assert identity.disconnect
    assert_not Platform::Identity.exists?(identity.id)
  end

  test "a verified email with mail configured keeps the last way in" do
    user = Platform::User.create!(first_name: "G", last_name: "Only", email: "gonly@example.com", email_verified_at: Time.current)
    identity = user.identities.create!(provider: "google_oauth2", uid: "sub-2")

    assert identity.disconnectable?
  end

  test "the last way in cannot be removed" do
    user = Platform::User.create!(first_name: "G", last_name: "Only", email: "gonly@example.com", email_verified_at: Time.current)
    identity = user.identities.create!(provider: "google_oauth2", uid: "sub-2")

    with_mail_unconfigured do
      assert_not identity.disconnectable?
      assert_not identity.disconnect
    end
    assert_includes identity.errors.where(:base).map(&:type), :last_method
    assert Platform::Identity.exists?(identity.id)
  end

  test "an unverified email without a password is not a way in" do
    user = Platform::User.create!(first_name: "G", last_name: "Only", email: "gonly@example.com")
    identity = user.identities.create!(provider: "google_oauth2", uid: "sub-2")

    assert_not identity.disconnectable?
  end

  test "credentials come from the environment and an absent pair means unconfigured" do
    assert_not Platform::Identity.google_configured?

    ENV["GOOGLE_CLIENT_ID"] = "id"
    assert_not Platform::Identity.google_configured?
    ENV["GOOGLE_CLIENT_SECRET"] = "secret"
    assert_equal({ client_id: "id", client_secret: "secret" }, Platform::Identity.google_credentials)
  ensure
    ENV.delete("GOOGLE_CLIENT_ID")
    ENV.delete("GOOGLE_CLIENT_SECRET")
  end

  private

  def with_rails_env(name)
    previous = Rails.env
    Rails.env = name
    yield
  ensure
    Rails.env = previous
  end
end
