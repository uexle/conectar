require "test_helper"

class Organizations::PermissionTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
  end

  teardown do
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "resource must be in the tenant catalog" do
    Tenancy::Record.with_tenant("acme") do
      permission = Organizations::Permission.new(
        role: Organizations::Role.create!(name: "tmp"),
        project: "*",
        resource: "invoices",
        action: "read",
        scope: "all"
      )

      assert_not permission.valid?
      assert permission.errors.of_kind?(:resource, :inclusion)
    end
  end

  test "scope must be own or all" do
    Tenancy::Record.with_tenant("acme") do
      permission = Organizations::Permission.new(
        role: Organizations::Role.create!(name: "scoped"),
        project: "*",
        resource: "*",
        action: "manage",
        scope: "team"
      )

      assert_not permission.valid?
      assert permission.errors.of_kind?(:scope, :inclusion)
    end
  end

  test "tenant resources cannot be scoped to a single project" do
    Tenancy::Record.with_tenant("acme") do
      project = Organizations::Project.order(:id).first
      permission = Organizations::Permission.new(
        role: Organizations::Role.create!(name: "bad"),
        project: project.identifier,
        resource: "groups",
        action: "read",
        scope: "all"
      )

      assert_not permission.valid?
      assert permission.errors.of_kind?(:resource, :inclusion)
      assert_not Authorization::Catalog.valid_tuple?(
        project: project.identifier, resource: "groups", action: "read", scope: "all"
      )
      assert Authorization::Catalog.valid_tuple?(
        project: "*", resource: "groups", action: "read", scope: "all"
      )
      assert Authorization::Catalog.valid_tuple?(
        project: project.identifier, resource: "schema", action: "read", scope: "all"
      )
    end
  end
end
