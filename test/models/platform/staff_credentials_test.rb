require "test_helper"

class Platform::StaffCredentialsTest < ActiveSupport::TestCase
  setup do
    @user = platform_users(:staff)
  end

  teardown do
    ENV.delete("CONNECTAR_STAFF_PASSWORD")
    ENV.delete("CONNECTAR_STAFF_EMAIL")
  end

  test "updates the staff password when the env secret changed" do
    ENV["CONNECTAR_STAFF_EMAIL"] = @user.email
    ENV["CONNECTAR_STAFF_PASSWORD"] = "rotated-secret"

    Platform::StaffCredentials.sync!

    assert @user.reload.authenticate("rotated-secret")
  end

  test "skips the write when the current digest already matches" do
    ENV["CONNECTAR_STAFF_EMAIL"] = @user.email
    ENV["CONNECTAR_STAFF_PASSWORD"] = "password"
    digest = @user.password_digest

    Platform::StaffCredentials.sync!

    assert_equal digest, @user.reload.password_digest
  end

  test "no-ops when the password env is blank" do
    ENV["CONNECTAR_STAFF_EMAIL"] = @user.email
    ENV.delete("CONNECTAR_STAFF_PASSWORD")
    digest = @user.password_digest

    Platform::StaffCredentials.sync!

    assert_equal digest, @user.reload.password_digest
  end

  test "no-ops when the staff user is missing" do
    ENV["CONNECTAR_STAFF_EMAIL"] = "missing-ops@example.com"
    ENV["CONNECTAR_STAFF_PASSWORD"] = "rotated-secret"

    assert_nothing_raised { Platform::StaffCredentials.sync! }
  end
end
