require "test_helper"

class Platform::CatalogTest < ActiveSupport::TestCase
  test "sections expose the closed resource list" do
    section = Platform::Catalog.sections.sole

    assert_equal "*", section.fetch(:id)
    assert_equal :platform, section.fetch(:kind)
    assert_equal Platform::Permission::RESOURCES, section.fetch(:resources)
    assert_empty Platform::Catalog.scopes
  end

  test "valid_tuple? accepts known resource and action pairs" do
    assert Platform::Catalog.valid_tuple?(resource: "groups", action: "manage")
    assert Platform::Catalog.valid_tuple?(resource: "emails", action: "read")
    assert_not Platform::Catalog.valid_tuple?(resource: "projects", action: "read")
  end
end
