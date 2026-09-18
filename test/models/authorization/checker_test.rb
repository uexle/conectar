require "test_helper"

class Authorization::CheckerTest < ActiveSupport::TestCase
  test "unions allows from the user's groups and denies the rest" do
    member = Authorization::Checker.new(platform_users(:one))
    staff = Authorization::Checker.new(platform_users(:staff))

    assert member.allow?(:organizations, :read)
    assert_not member.allow?(:organizations, :create)
    assert_not member.allow?(:admin, :read)

    assert staff.allow?(:admin, :manage)
    assert staff.allow?(:admin, :read)
    assert staff.allow?(:organizations, :delete)
    assert staff.allow?(:billing, :update)
  end

  test "Platform::User#allow? delegates to the checker" do
    assert platform_users(:one).allow?(:organizations, :read)
    assert_not platform_users(:one).allow?(:admin, :manage)
  end

  test "allow? ignores unknown context so a subclass can overlay project and scope" do
    assert Authorization::Checker.new(platform_users(:one)).allow?(:organizations, :read, project: "acme")
  end

  test "subclass overlays applies?" do
    checker = Class.new(Authorization::Checker) do
      def applies?(*)
        false
      end
    end

    assert_not checker.new(platform_users(:one)).allow?(:organizations, :read)
  end
end
