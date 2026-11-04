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
    # Groups has no item of its own until the People and access tabs: the area item marks it.
    assert_select "aside a[data-nav-key=access][href=?][aria-current=page]", staff_users_path, text: /People and access/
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
    assert_select "header nav[aria-label=Breadcrumb] a", text: "Groups"
    assert_select "header nav[aria-label=Breadcrumb] [aria-current=page]", text: "Group #{group.id}"

    get edit_staff_group_url(group, host: admin_host)
    assert_response :success
    assert_select "input[type=checkbox][name=?]", "member_ids[]", count: 0
    assert_select "input[type=checkbox][name=?]", "role_ids[]", count: 0
    assert_select "section.card h2", text: "Members"
    assert_select "section.card h2", text: "Roles"
    assert_select "input[type=search][aria-label=Members]"
    assert_select "input[type=search][aria-label=Roles]"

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

    get staff_group_member_choices_url(platform_groups(:admins), host: admin_host)
    assert_redirected_to staff_login_url(host: admin_host)
  end

  test "searches staff members and roles without listing the excluded id" do
    sign_in_as platform_users(:staff)
    group = Platform::Group.create!(name: "Ops")
    user = platform_users(:one)

    get staff_group_member_choices_url(group, host: admin_host), params: { q: user.email }
    assert_response :success
    assert_select "button", text: user.name

    get staff_group_member_choices_url(group, host: admin_host), params: { q: user.id, exclude_ids: [ user.id ] }
    assert_response :success
    assert_select "button", text: user.name, count: 0

    get staff_group_role_choices_url(group, host: admin_host), params: { q: "Member" }
    assert_response :success
    assert_select "button", text: "Member"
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
    assert_select "button", count: Organizations::Model::Entry::CHOICE_LIMIT
    assert_select "button", text: "Aaa21 Pick", count: 0

    get staff_group_member_choices_url(group, host: admin_host), params: { q: "Aaa21" }
    assert_response :success
    assert_select "button", text: "Aaa21 Pick"
  end

  test "member choices list nobody without platform_users read" do
    platform_permissions(:staff_platform_users_manage).destroy!
    sign_in_as platform_users(:staff)
    group = Platform::Group.create!(name: "Ops")

    get staff_group_member_choices_url(group, host: admin_host), params: { q: platform_users(:one).email }
    assert_response :success
    assert_select "button", count: 0
  end

  private
  def admin_host = "admin.conectar.localhost"
end
