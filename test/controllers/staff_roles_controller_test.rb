require "test_helper"

class StaffRolesControllerTest < ActionDispatch::IntegrationTest
  setup { host! "admin.conectar.localhost" }

  test "lists seed roles for staff" do
    sign_in_as platform_users(:staff)
    get staff_roles_url(host: admin_host)

    assert_response :success
    assert_select "title", text: "Roles · conectar"
    assert_select "td", text: "Member"
    assert_select "td", text: "Staff"
    assert_select "aside a[data-nav-key=access][aria-current=page]", text: /People and access/
  end

  test "shows and edits permissions without scope" do
    sign_in_as platform_users(:staff)
    role = platform_roles(:staff)

    get staff_role_url(role, host: admin_host)
    assert_response :success
    assert_select "td", text: "organizations"
    assert_select "th", text: "Scope", count: 0

    get edit_staff_role_url(role, host: admin_host)
    assert_response :success
    assert_select "input[type=checkbox][name=?]", "permissions[*][organizations][actions][]"
    assert_select "select[name=?]", "permissions[*][organizations][scope]", count: 0

    patch staff_role_url(role, host: admin_host),
      params: {
        platform_role: { name: "Staff" },
        permissions: {
          "*" => {
            "organizations" => { "actions" => %w[ read create update delete ] },
            "platform_users" => { "actions" => %w[ read create update delete ] },
            "billing" => { "actions" => %w[ read ] },
            "groups" => { "actions" => %w[ read create update delete ] },
            "roles" => { "actions" => %w[ read create update delete ] }
          }
        }
      }

    assert_redirected_to staff_role_path(role)
    assert_includes role.reload.permissions.pluck(:resource, :action), [ "billing", "read" ]
    assert_not role.permissions.exists?(resource: "billing", action: "manage")
  end

  test "the role editor offers only read on emails and ignores other actions" do
    sign_in_as platform_users(:staff)
    role = platform_roles(:staff)

    get edit_staff_role_url(role, host: admin_host)
    assert_select "input[type=checkbox][name=?][value=read]", "permissions[*][emails][actions][]", count: 1
    assert_select "input[type=checkbox][name=?]", "permissions[*][emails][actions][]", count: 1
    assert_select "input[type=checkbox][name=?]", "permissions[*][groups][actions][]", count: 4

    patch staff_role_url(role, host: admin_host),
      params: {
        platform_role: { name: "Staff" },
        permissions: { "*" => { "emails" => { "actions" => %w[ read create update delete ] } } }
      }

    assert_equal [ [ "emails", "read" ] ], role.reload.permissions.where(resource: "emails").pluck(:resource, :action)
  end

  test "the role editor offers only read on audit and ignores other actions" do
    sign_in_as platform_users(:staff)
    role = platform_roles(:staff)

    get edit_staff_role_url(role, host: admin_host)
    assert_select "input[type=checkbox][name=?][value=read]", "permissions[*][audit][actions][]", count: 1
    assert_select "input[type=checkbox][name=?]", "permissions[*][audit][actions][]", count: 1

    patch staff_role_url(role, host: admin_host),
      params: {
        platform_role: { name: "Staff" },
        permissions: { "*" => { "audit" => { "actions" => %w[ read create update delete ] } } }
      }

    assert_equal [ [ "audit", "read" ] ], role.reload.permissions.where(resource: "audit").pluck(:resource, :action)
  end

  test "the role editor offers read and update on settings" do
    sign_in_as platform_users(:staff)
    role = platform_roles(:staff)

    get edit_staff_role_url(role, host: admin_host)
    assert_select "input[type=checkbox][name=?]", "permissions[*][settings][actions][]", count: 2

    patch staff_role_url(role, host: admin_host),
      params: {
        platform_role: { name: "Staff" },
        permissions: { "*" => { "settings" => { "actions" => %w[ read create update delete ] } } }
      }

    assert_equal %w[ read update ], role.reload.permissions.where(resource: "settings").order(:action).pluck(:action)
  end

  test "protects the staff seed role from destroy" do
    sign_in_as platform_users(:staff)
    staff_role = platform_roles(:staff)

    assert_no_difference -> { Platform::Role.count } do
      delete staff_role_url(staff_role, host: admin_host)
    end
    assert_redirected_to staff_role_path(staff_role)
  end

  test "forbids staff without roles permission" do
    user = platform_users(:one)
    Platform::Membership.grant_restricted!(platform_user: user, group: platform_groups(:admins))
    platform_roles(:staff).permissions.where(resource: "roles").delete_all

    sign_in_as user
    get staff_roles_url(host: admin_host)
    assert_response :forbidden
  end

  private
  def admin_host = "admin.conectar.localhost"
end
