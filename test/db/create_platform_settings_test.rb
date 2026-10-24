require "test_helper"
require Rails.root.join("db/migrate/20261024120000_create_platform_settings")

class CreatePlatformSettingsTest < ActiveSupport::TestCase
  test "gives settings read and update to the roles of the admins group, once, and leaves other roles alone" do
    staff = platform_roles(:staff)
    staff.permissions.where(resource: "settings").delete_all

    2.times { ActiveRecord::Migration.suppress_messages { CreatePlatformSettings.new.up } }

    assert_equal [ %w[ settings read ], %w[ settings update ] ],
      staff.permissions.where(resource: "settings").order(:action).pluck(:resource, :action)
    assert_not platform_roles(:member).permissions.exists?(resource: "settings")
  end
end
