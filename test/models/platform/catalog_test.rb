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

  test "the email log only offers read in the editors" do
    assert_equal %w[ read ], Platform::Catalog.ui_actions_for("emails")
    assert_equal Platform::Catalog.ui_actions, Platform::Catalog.ui_actions_for("groups")
  end

  test "settings are read and updated, nothing else" do
    assert_includes Platform::Permission::RESOURCES, "settings"
    assert_equal %w[ read update ], Platform::Catalog.ui_actions_for("settings")
    assert Platform::Catalog.valid_tuple?(resource: "settings", action: "update")
    assert_not Platform::Catalog.valid_tuple?(resource: "settings", action: "delete")
    assert_not Platform::Catalog.valid_tuple?(resource: "emails", action: "manage")
  end
end
