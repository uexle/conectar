require "test_helper"

class StaffGroupsControllerTest < ActionDispatch::IntegrationTest
  setup { host! "admin.conectar.localhost" }

  test "lists seed groups for staff" do
    sign_in_as platform_users(:staff)
    get staff_groups_url(host: admin_host)

    assert_response :success
    assert_select "title", text: "Groups · conectar"
    assert_select "td", text: "Users"
    assert_select "td", text: "Admins"
    assert_select "aside a[href=?][aria-current=page]", staff_groups_path, text: /Groups/
    assert_select "aside a[href=?]", staff_roles_path, text: /Roles/
  end

  test "creates a group, shows members, and protects seed destroy" do
    sign_in_as platform_users(:staff)

    post staff_groups_url(host: admin_host),
      params: { platform_group: { name: "Ops" }, formable_surface: "modal" },
      as: :turbo_stream

    group = Platform::Group.find_by!(name: "Ops")
    assert_response :success
    assert_match(/\A[a-z0-9]{12}\z/, group.identifier)

    get staff_group_url(group, host: admin_host)
    assert_response :success
    assert_select ".breadcrumbs a", text: "Groups"
    assert_select ".breadcrumbs span", text: "Group #{group.id}"

    get edit_staff_group_url(group, host: admin_host)
    assert_response :success
    assert_select "input[type=checkbox][name=?]", "member_ids[]"
    assert_select "input[type=checkbox][name=?]", "role_ids[]"

    patch staff_group_url(group, host: admin_host),
      params: {
        platform_group: { name: "Ops" },
        member_ids: [ "", platform_users(:one).id ],
        role_ids: [ "", platform_roles(:member).id ]
      }
    assert_redirected_to staff_group_path(group)
    assert_equal [ platform_users(:one).id ], group.reload.platform_user_ids
    assert_equal [ platform_roles(:member).id ], group.role_ids

    admins = platform_groups(:admins)
    assert_no_difference -> { Platform::Group.count } do
      delete staff_group_url(admins, host: admin_host)
    end
    assert_redirected_to staff_group_path(admins)
  end

  test "rejects a portal user and apex host" do
    sign_in_as platform_users(:one)
    get staff_groups_url(host: admin_host)
    assert_redirected_to staff_login_url(host: admin_host)

    get "http://conectar.localhost/groups"
    assert_response :not_found
  end

  private
  def admin_host = "admin.conectar.localhost"
end
