require "test_helper"
require Rails.root.join("db/migrate/20261018150100_grant_emails_read_to_platform_admins")

class GrantEmailsReadToPlatformAdminsTest < ActiveSupport::TestCase
  test "gives emails:read to the roles of the admins group, once, and leaves other roles alone" do
    staff = platform_roles(:staff)
    staff.permissions.where(resource: "emails").delete_all

    2.times { ActiveRecord::Migration.suppress_messages { GrantEmailsReadToPlatformAdmins.new.up } }

    assert_equal [ [ "emails", "read" ] ], staff.permissions.where(resource: "emails").pluck(:resource, :action)
    assert_not platform_roles(:member).permissions.exists?(resource: "emails")
  end
end
