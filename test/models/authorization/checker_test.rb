require "test_helper"

class Authorization::CheckerTest < ActiveSupport::TestCase
  test "unions allows from the user's groups and denies the rest" do
    member = Authorization::Checker.new(platform_users(:one))
    staff = Authorization::Checker.new(platform_users(:staff))

    assert_not member.allow?(:organizations, :read)
    assert_not member.allow?(:platform_users, :read)

    assert staff.allow?(:organizations, :manage)
    assert staff.allow?(:platform_users, :manage)
    assert staff.allow?(:organizations, :delete)
    assert staff.allow?(:billing, :update)
  end

  test "Platform::User#allow? delegates to the checker" do
    assert_not platform_users(:one).allow?(:organizations, :read)
    assert platform_users(:staff).allow?(:organizations, :manage)
  end

  test "allow? ignores unknown context so a subclass can overlay project and scope" do
    assert_not Authorization::Checker.new(platform_users(:one)).allow?(:organizations, :read, project: "acme")
    assert Authorization::Checker.new(platform_users(:staff)).allow?(:organizations, :read, project: "acme")
  end

  # Sem o cache de SQL, que esconderia a repetição da carga.
  test "loads the permissions on the first check and keeps them" do
    Platform::User.uncached do
      checker = Authorization::Checker.new(platform_users(:staff))
      assert checker.allow?(:organizations, :manage)

      assert_no_queries do
        assert checker.allow?(:billing, :update)
        assert checker.allow?(:platform_users, :read, project: "acme")
        assert_not checker.allow?(:unknown, :read)
      end
    end
  end

  test "subclass overlays applies?" do
    checker = Class.new(Authorization::Checker) do
      def applies?(*)
        false
      end
    end

    assert_not checker.new(platform_users(:staff)).allow?(:organizations, :read)
  end
end
