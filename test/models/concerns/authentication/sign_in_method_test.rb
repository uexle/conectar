require "test_helper"

# How a person enters, as the people list says it, and when they last showed up (one query).
class Authentication::SignInMethodTest < ActiveSupport::TestCase
  test "an unverified email comes first" do
    user = Platform::User.new(password: "password", email_verified_at: nil)

    assert_equal :unverified_email, user.sign_in_method(email_code: true)
  end

  test "verified with a password enters with password and code where the code exists" do
    user = Platform::User.new(password: "password", email_verified_at: Time.current)

    assert_equal :password_and_code, user.sign_in_method(email_code: true)
  end

  test "verified with a password and no code on the host enters with the password" do
    user = Platform::User.new(password: "password", email_verified_at: Time.current)

    assert_equal :password, user.sign_in_method(email_code: false)
  end

  test "verified without a password enters with the code by email" do
    user = Platform::User.new(email_verified_at: Time.current)

    assert_equal :email_code, user.sign_in_method(email_code: true)
  end

  test "last_seen_at_by_id keeps the latest session of each person in one query" do
    one = platform_users(:one)
    two = platform_users(:two)
    Platform::Session.where(platform_user: [ one, two ]).delete_all
    one.sessions.create!(last_seen_at: 2.days.ago)
    latest = one.sessions.create!(last_seen_at: 1.hour.ago).last_seen_at

    seen = assert_queries_count(1) { Platform::User.last_seen_at_by_id([ one.id, two.id ]) }

    assert_in_delta latest, seen[one.id], 1.second
    assert_not seen.key?(two.id)
  end
end
