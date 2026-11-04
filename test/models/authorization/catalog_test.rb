require "test_helper"

class Authorization::CatalogTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
  end

  teardown do
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "sections split tenant resources from project resources" do
    Tenancy::Record.with_tenant("acme") do
      project = Organizations::Project.order(:id).first
      sections = Authorization::Catalog.sections

      general = sections.first
      assert_equal "*", general.fetch(:id)
      assert_equal :tenant, general.fetch(:kind)
      assert_equal %w[* users groups roles projects api emails audit settings], general.fetch(:resources)

      project_section = sections.find { |section| section.fetch(:id) == project.identifier }
      assert_equal :project, project_section.fetch(:kind)
      assert_equal %w[* schema], project_section.fetch(:resources)
      assert_equal project.name, project_section.fetch(:label)
    end
  end

  test "published model identifiers join the project catalog" do
    Tenancy::Record.with_tenant("acme") do
      project = Organizations::Project.order(:id).first
      model = Organizations::Model.create!(project:, name: "Invoice", identifier: "invoices")
      model.update!(publication_status: "published", published_at: Time.current)

      assert_includes Authorization::Catalog.project_resources(project.identifier), "invoices"
      assert Authorization::Catalog.valid_tuple?(
        project: project.identifier, resource: "invoices", action: "read", scope: "all"
      )
      assert_not Authorization::Catalog.valid_tuple?(
        project: project.identifier, resource: "unknown", action: "read", scope: "all"
      )
    end
  end

  test "emails is a tenant-wide resource that only fits project *" do
    Tenancy::Record.with_tenant("acme") do
      project = Organizations::Project.order(:id).first

      assert_includes Authorization::Catalog.tenant_wide_resources, "emails"
      assert Authorization::Catalog.valid_tuple?(project: "*", resource: "emails", action: "read", scope: "all")
      assert_not Authorization::Catalog.valid_tuple?(project: project.identifier, resource: "emails", action: "read", scope: "all")
    end
  end

  test "the email log only offers read in the editors" do
    assert_equal %w[ read ], Authorization::Catalog.ui_actions_for("emails")
    assert_equal Authorization::Catalog.ui_actions, Authorization::Catalog.ui_actions_for("users")
  end

  test "api is only the api gate and settings are read and updated, tenant-wide" do
    Tenancy::Record.with_tenant("acme") do
      tuple = ->(resource, action, project: "*") { Authorization::Catalog.valid_tuple?(project:, resource:, action:, scope: "all") }

      assert_equal %w[ read ], Authorization::Catalog.ui_actions_for("api")
      assert_equal %w[ read update ], Authorization::Catalog.ui_actions_for("settings")
      assert_includes Authorization::Catalog.tenant_wide_resources, "settings"
      assert tuple.("api", "read")
      %w[ create update delete manage ].each { |action| assert_not tuple.("api", action), "api:#{action}" }
      assert tuple.("settings", "read")
      assert tuple.("settings", "update")
      assert_not tuple.("settings", "manage")
      assert_not tuple.("settings", "read", project: Organizations::Project.order(:id).first.identifier)
    end
  end
end
