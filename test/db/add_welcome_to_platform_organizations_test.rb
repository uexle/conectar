require "test_helper"
require Rails.root.join("db/migrate/20261101120000_add_welcome_to_platform_organizations")

class AddWelcomeToPlatformOrganizationsTest < ActiveSupport::TestCase
  teardown { Platform::Organization.reset_column_information }

  test "environments already ready skip the welcome, the others start counting from zero, and it reverses" do
    ready = Platform::Organization.register(platform_user: platform_users(:one), name: "Ready", slug: "readyorg")
    waiting = Platform::Organization.register(platform_user: platform_users(:two), name: "Waiting", slug: "waitingorg")
    ready.update_columns(status: "success", updated_at: Time.utc(2026, 10, 1, 12))

    migration = AddWelcomeToPlatformOrganizations.new
    ActiveRecord::Migration.suppress_messages do
      migration.migrate(:down)
      migration.migrate(:up)
    end
    Platform::Organization.reset_column_information

    assert_equal Time.utc(2026, 10, 1, 12), ready.reload.ready_at
    assert_equal Platform::Organization::WELCOME_VIEWS, ready.welcome_views
    assert_not ready.welcoming?
    assert_nil waiting.reload.ready_at
    assert_equal 0, waiting.welcome_views
  end
end
