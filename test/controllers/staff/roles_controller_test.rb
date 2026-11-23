require "test_helper"

class Staff::RolesControllerTest < ActionDispatch::IntegrationTest
  setup { host! admin_host }

  test "lists seed roles as cards for staff" do
    sign_in_as platform_users(:staff)
    get staff_roles_url(host: admin_host)

    assert_response :success
    assert_select "title", text: "People and access · conectar"
    assert_select "li[data-record-id] a[data-turbo-frame=record_panel]", text: "Member"
    assert_select "li[data-record-id] a", text: "Staff"
    assert_select "li[data-record-id] [aria-label=?]", "Protected", minimum: 1
    assert_select "aside a[data-nav-key=access][aria-current=page]", text: /People and access/
    assert_select "input[type=search][placeholder=?]", "Search roles"
    assert_select "button[data-command='New role'][aria-keyshortcuts=N]", count: 1
  end

  test "the sheet only reads and the editor has General alone, without scope or profiles" do
    sign_in_as platform_users(:staff)
    role = platform_roles(:staff)

    get staff_roles_url(record: role.id, host: admin_host)
    assert_select "turbo-frame#record_panel h2", text: "Staff"
    assert_select "#record_panel a[data-command='Open page']"
    assert_select "turbo-frame#record_panel form", count: 0

    get edit_staff_role_url(role, host: admin_host)
    assert_response :success
    assert_select "section[data-card='*general'][data-open=true]"
    assert_select "section[data-card]", count: 1
    assert_select "input[type=radio][name^=profile]", count: 0
    assert_select "input[type=checkbox][name=?]", "permissions[*][organizations][actions][]", count: 4
    assert_select "input[name=?]", "permissions[*][organizations][scope]", count: 0
    assert_select "input[type=checkbox][name=?]", "permissions[*][emails][actions][]", count: 1
    assert_select "input[type=checkbox][name=?]", "permissions[*][settings][actions][]", count: 2
    assert_select "input[type=checkbox][name=?]", "permissions[*][audit][actions][]", count: 1
  end

  test "the editor's summary follows the boxes, marks what is new and saves nothing" do
    sign_in_as platform_users(:staff)
    role = Platform::Role.create!(name: "Auditor")

    post staff_role_summary_url(role, host: admin_host), params: { permissions: { "*" => { "audit" => { "actions" => %w[ read ] } } } }
    assert_response :success
    assert_select "turbo-frame#role_summary mark", count: 1
    assert_empty role.reload.permissions
  end

  test "saves the boxes without scope and ignores actions a resource does not have" do
    sign_in_as platform_users(:staff)
    role = platform_roles(:staff)

    patch staff_role_url(role, host: admin_host), params: {
      platform_role: { name: "Staff" },
      permissions: { "*" => {
        "organizations" => { "actions" => %w[ read create update delete ] },
        "billing" => { "actions" => %w[ read ] },
        "emails" => { "actions" => %w[ read create update delete ] },
        "audit" => { "actions" => %w[ read create update delete ] },
        "settings" => { "actions" => %w[ read create update delete ] }
      } }
    }

    assert_redirected_to staff_role_path(role)
    rows = role.reload.permissions.pluck(:resource, :action)
    assert_includes rows, [ "billing", "read" ]
    assert_includes rows, [ "organizations", "manage" ]
    assert_equal [ [ "emails", "read" ] ], rows.select { |resource, _| resource == "emails" }
    assert_equal [ [ "audit", "read" ] ], rows.select { |resource, _| resource == "audit" }
    assert_equal %w[ read update ], rows.select { |resource, _| resource == "settings" }.map(&:last).sort
  end

  test "creates a role and protects the staff seed role from destroy" do
    sign_in_as platform_users(:staff)

    post staff_roles_url(host: admin_host), params: { platform_role: { name: "Support" } }
    support = Platform::Role.find_by!(name: "Support")
    assert_redirected_to edit_staff_role_url(support, host: admin_host)

    staff_role = platform_roles(:staff)
    assert_no_difference -> { Platform::Role.count } do
      delete staff_role_url(staff_role, host: admin_host)
    end
    assert_redirected_to staff_role_path(staff_role)
  end

  test "the role's page reads the sentences and links to the editor" do
    sign_in_as platform_users(:staff)
    role = platform_roles(:staff)

    get staff_role_url(role, host: admin_host)
    assert_response :success
    assert_select "#detail-panel-title", text: "Staff"
    assert_select "[data-access-summary]"
    assert_select "a[href=?]", edit_staff_role_path(role, from: "show"), text: "Edit"
    assert_select "input[type=checkbox]", count: 0
  end

  test "hides roles from staff without roles permission" do
    user = platform_users(:one)
    Platform::Membership.grant_restricted!(platform_user: user, group: platform_groups(:admins))
    platform_roles(:staff).permissions.where(resource: "roles").delete_all

    sign_in_as user
    get staff_roles_url(host: admin_host)
    assert_response :not_found
    get staff_role_url(platform_roles(:staff), host: admin_host)
    assert_response :not_found
  end

  private
  def admin_host = "admin.conectar.localhost"
end
