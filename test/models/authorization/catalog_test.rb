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
      assert_equal %w[* users groups roles projects api], general.fetch(:resources)

      project_section = sections.find { |section| section.fetch(:id) == project.identifier }
      assert_equal :project, project_section.fetch(:kind)
      assert_equal %w[* schema], project_section.fetch(:resources)
      assert_equal project.name, project_section.fetch(:label)
    end
  end
end
