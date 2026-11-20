require "test_helper"

class Staff::GroupsControllerTest < ActionDispatch::IntegrationTest
  setup { host! "admin.conectar.localhost" }

  test "lists seed groups for staff" do
    sign_in_as platform_users(:staff)
    get staff_groups_url(host: admin_host)

    assert_response :success
    assert_select "title", text: "People and access · conectar"
    assert_select "button[data-command='New group'][aria-keyshortcuts=N]", count: 1
    assert_select "h1", text: "People and access"
    assert_select "li[data-record-id] a", text: "Users"
    assert_select "li[data-record-id] a", text: "Admins"
    assert_select "li[data-record-id] [aria-label=?]", "Protected"
    assert_select "aside a[data-nav-key=access][href=?][aria-current=page]", staff_users_path, text: /People and access/
    assert_equal [ "People", "Groups", "Roles" ], css_select("nav[aria-label='People and access'] a").map { |tab| tab.text.strip }
    assert_select "nav[aria-label='People and access'] a[href=?][aria-current=page]", staff_groups_path
  end

  test "creates a group, shows members, and protects seed destroy" do
    sign_in_as platform_users(:staff)

    post staff_groups_url(host: admin_host), params: { platform_group: { name: "Ops" } }

    group = Platform::Group.find_by!(name: "Ops")
    assert_redirected_to staff_groups_url(record: group.id, host: admin_host)
    assert_match(/\A[a-z0-9]{12}\z/, group.identifier)

    get staff_group_url(group, host: admin_host)
    assert_response :success
    assert_select "header nav[aria-label=Breadcrumb] a", text: "Groups"
    assert_select "header nav[aria-label=Breadcrumb] [aria-current=page]", text: "Ops"
    assert_select "h3", text: "Members"
    assert_select "button[data-command=Edit][aria-keyshortcuts=E]", count: 1
    assert_select "h3", text: "Roles"
    assert_select "h3", text: "Details"

    get edit_staff_group_url(group, host: admin_host)
    assert_response :success
    assert_select "input[name=?]", "platform_group[name]"

    patch staff_group_url(group, host: admin_host),
      params: { member_ids: [ "", platform_users(:one).id ] }
    assert_redirected_to staff_group_path(group)
    assert_equal [ platform_users(:one).id ], group.reload.platform_user_ids

    patch staff_group_url(group, host: admin_host),
      params: { role_ids: [ "", platform_roles(:member).id ] }
    assert_redirected_to staff_group_path(group)
    assert_equal [ platform_roles(:member).id ], group.reload.role_ids

    admins = platform_groups(:admins)
    get staff_groups_url(record: admins.id, host: admin_host)
    assert_select "turbo-frame#record_panel button[disabled]", text: "Delete group"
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

    get staff_group_member_choices_url(platform_groups(:admins), host: admin_host)
    assert_redirected_to staff_login_url(host: admin_host)
  end

  test "a refused member or role change shows one toast and no callout in the section" do
    sign_in_as platform_users(:staff)
    group = Platform::Group.create!(name: "Ops")

    [ { member_ids: [ "", 999_999 ] }, { role_ids: [ "", 999_999 ] } ].each do |change|
      patch staff_group_url(group, host: admin_host), params: { surface: "panel" }.merge(change)

      assert_response :unprocessable_entity
      assert_select "#toasts [data-flash=alert]", count: 1
      assert_select "turbo-frame#record_panel [role=alert]", count: 0
    end
  end

  test "searches staff members and roles without listing the excluded id" do
    sign_in_as platform_users(:staff)
    group = Platform::Group.create!(name: "Ops")
    user = platform_users(:one)

    get staff_group_member_choices_url(group, host: admin_host), params: { q: user.email }
    assert_response :success
    assert_select "li[role=option]", text: user.name

    get staff_group_member_choices_url(group, host: admin_host), params: { q: user.id, exclude_ids: [ user.id ] }
    assert_response :success
    assert_select "li[role=option]", text: user.name, count: 0

    get staff_group_role_choices_url(group, host: admin_host), params: { q: "Member" }
    assert_response :success
    assert_select "li[role=option]", text: "Member"
  end

  test "member choices return at most 20 people" do
    sign_in_as platform_users(:staff)
    group = Platform::Group.create!(name: "Ops")
    digest = BCrypt::Password.create("password", cost: 4)
    21.times do |index|
      Platform::User.create!(
        first_name: format("Aaa%02d", index + 1),
        last_name: "Pick",
        email: "aaa#{index}@example.com",
        password_digest: digest
      )
    end

    get staff_group_member_choices_url(group, host: admin_host)
    assert_response :success
    assert_select "li[role=option]", count: Organizations::Model::Entry::CHOICE_LIMIT
    assert_select "li[role=option]", text: "Aaa21 Pick", count: 0

    get staff_group_member_choices_url(group, host: admin_host), params: { q: "Aaa21" }
    assert_response :success
    assert_select "li[role=option]", text: "Aaa21 Pick"
  end

  test "member choices list nobody without platform_users read" do
    platform_permissions(:staff_platform_users_manage).destroy!
    sign_in_as platform_users(:staff)
    group = Platform::Group.create!(name: "Ops")

    get staff_group_member_choices_url(group, host: admin_host), params: { q: platform_users(:one).email }
    assert_response :success
    assert_select "li[role=option]", count: 0
  end

  private
  def admin_host = "admin.conectar.localhost"
end
