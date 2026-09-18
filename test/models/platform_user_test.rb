require "test_helper"

class PlatformUserTest < ActiveSupport::TestCase
  test "downcases and strips email" do
    platform_user = PlatformUser.new(email: " DOWNCASED@EXAMPLE.COM ")
    assert_equal "downcased@example.com", platform_user.email
  end
end
