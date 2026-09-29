require "test_helper"

class Platform::RoleTest < ActiveSupport::TestCase
  setup do
    @staff = platform_roles(:staff)
    @member = platform_roles(:member)
    @actor = platform_users(:staff)
  end

  test "seed roles are protected from destroy" do
    assert_not @member.destroy
    assert_not @staff.destroy
  end

  test "covered_by? is true when the actor holds every permission" do
    assert @staff.covered_by?(@actor)
  end

  test "covered_by? is false when the actor lacks a permission" do
    assert_not @staff.covered_by?(platform_users(:two))
  end

  test "replace_permissions! writes a new matrix for staff" do
    assert @staff.replace_permissions!(
      [ { resource: "organizations", action: "read" }, { resource: "admin", action: "manage" } ],
      actor: @actor
    )

    assert_equal %w[ admin organizations ], @staff.permissions.order(:resource).pluck(:resource)
  end

  test "replace_permissions! rejects escalation" do
    assert_not @member.replace_permissions!(
      [ { resource: "admin", action: "manage" } ],
      actor: platform_users(:two)
    )
    assert @member.errors.added?(:base, :escalation)
  end
end
