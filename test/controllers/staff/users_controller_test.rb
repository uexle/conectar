require "test_helper"

class Staff::UsersControllerTest < ActionDispatch::IntegrationTest
  ADMIN = "admin.conectar.localhost".freeze

  setup do
    host! ADMIN
    sign_in_as platform_users(:staff)
  end

  test "lists people on the platform and adds one with a password" do
    get staff_users_url(host: ADMIN)

    assert_response :success
    assert_select "title", text: "People and access · conectar"
    assert_select "h1", text: "People and access"
    assert_select "aside a[data-nav-key=access][href=?][aria-current=page]", staff_users_path, text: /People and access/
    assert_equal [ "People", "Groups", "Roles" ], css_select("nav[aria-label='People and access'] a").map { |tab| tab.text.strip }
    assert_select "td span", text: platform_users(:one).email
    assert_select "h2", text: "Add person to the platform"
    assert_select "input[type=radio][value=email_code][disabled]"
    assert_select "input[name=?]", "platform_user[password]"

    assert_difference -> { Platform::User.count }, +1 do
      post staff_users_url(host: ADMIN), params: {
        entry: "email_code",
        platform_user: { first_name: "Ada", last_name: "Lovelace", email: "ada-staff@example.com", password: "password", password_confirmation: "password" }
      }
    end

    user = Platform::User.find_by!(email: "ada-staff@example.com")
    assert_redirected_to staff_users_url(host: ADMIN, record: user.id)
    assert user.groups.exists?(identifier: "users")
    assert user.authenticate("password"), "the admin host signs in with a password only"
  end

  test "shows how a person enters on the sheet" do
    user = Platform::User.create!(first_name: "Ada", last_name: "Lovelace", email: "nopass-staff@example.com")

    get staff_users_url(host: ADMIN, record: user.id)
    assert_select "button[data-command='Add person'][aria-keyshortcuts=N]", count: 1
    assert_select "#record_panel button[data-command=Edit]:not([aria-keyshortcuts])"
    assert_select "#record_panel button[data-command='Set password']:not([aria-keyshortcuts])"
    assert_select "#record_panel a[data-command='Open page']:not([aria-keyshortcuts])"
    assert_select "#record_panel [data-command='Remove from the platform']", count: 0
    assert_select "turbo-frame#record_panel section[data-record-id=?]", user.id.to_s do
      assert_select "span", text: "Not set"
      assert_select "span", text: "Not verified"
      assert_select "button", text: "Remove from the platform"
    end

    # The admin has no /api: no copy of an address in the shared views of People and access.
    assert_select "[data-command='Copy the API address'], [data-clipboard-text-value*='/api/']", false

    get staff_user_url(platform_users(:one), host: ADMIN)
    assert_select "span", text: "Set"
    assert_select "[data-command='Copy the API address']", false
    get staff_groups_url(host: ADMIN)
    assert_select "[data-command='Copy the API address']", false
    get staff_roles_url(host: ADMIN)
    assert_select "[data-command='Copy the API address']", false
  end

  test "setting a password for a person without one revokes their sessions" do
    user = Platform::User.create!(first_name: "Ada", last_name: "Lovelace", email: "nopass-edit@example.com")
    session = user.sessions.create!

    patch staff_user_url(user, host: ADMIN), params: { platform_user: { password: "new-password", password_confirmation: "new-password" } }

    assert_redirected_to staff_user_url(user, host: ADMIN)
    assert user.reload.authenticate("new-password")
    assert_not Platform::Session.exists?(session.id)
  end

  test "edit shows the email read-only, ignores a forged email and keeps the password" do
    user = platform_users(:one)

    get edit_staff_user_url(user, host: ADMIN)
    assert_response :success
    assert_select "input[name=?]", "platform_user[first_name]"
    assert_select "input[name=?]", "platform_user[email]", false
    assert_select "input[disabled][value=?]", user.email

    patch staff_user_url(user, host: ADMIN), params: {
      platform_user: { first_name: "Ada", email: "ada-forged@example.com", password: "", password_confirmation: "" }
    }

    assert_redirected_to staff_user_url(user, host: ADMIN)
    assert_equal I18n.t("flash.updated"), flash[:notice]
    assert_equal "Ada", user.reload.first_name
    assert_equal "one@example.com", user.email
    assert user.authenticate("password")
  end

  test "changes a person's groups from the sheet with one event per group" do
    user = platform_users(:one)
    alpha = Platform::Group.create!(name: "Alpha")
    users = Platform::Group.find_by!(identifier: "users")
    Platform::AuditEvent.delete_all

    patch staff_user_url(user, host: ADMIN), params: { surface: "panel", group_ids: [ "", users.id, alpha.id ] }

    assert_redirected_to staff_users_url(host: ADMIN, record: user.id)
    assert_equal [ "Alpha", "Users" ], user.groups.order(:name).pluck(:name)
    assert_equal 1, Platform::AuditEvent.where(action: "group.members_changed").count
  end

  test "refuses to remove a person who still has an organization, or oneself" do
    organization = Platform::Organization.register(platform_user: platform_users(:one), name: "Acme", slug: "acmestaffuser")
    assert organization.persisted?
    user = platform_users(:one)

    get staff_users_url(host: ADMIN, record: user.id)
    assert_select "button[disabled]", text: "Remove from the platform"
    assert_select "p", text: "This person still has an organization."

    assert_no_difference -> { Platform::User.count } do
      delete staff_user_url(user, host: ADMIN)
    end
    assert_redirected_to staff_user_url(user, host: ADMIN)

    staff = platform_users(:staff)
    assert_no_difference -> { Platform::User.count } do
      delete staff_user_url(staff, host: ADMIN)
    end
    assert_redirected_to staff_user_url(staff, host: ADMIN)
    assert_equal [ "You cannot delete your own account here." ], flash[:alert]
  end

  test "omits groups when the staff member cannot read them" do
    group = Platform::Group.create!(name: "Readers", restricted: true)
    role = Platform::Role.create!(name: "User reader")
    role.permissions.create!(resource: "platform_users", action: "read")
    group.group_roles.create!(role:)
    reader = Platform::User.create!(first_name: "Read", last_name: "Er", email: "reader-staff@example.com", password: "password", skip_default_group: true)
    Platform::Membership.grant_restricted!(platform_user: reader, group:)

    sign_out
    sign_in_as reader
    get staff_user_url(platform_users(:one), host: ADMIN)

    assert_response :success
    assert_select "h3", text: "Groups", count: 0
    assert_select "button", text: "Edit", count: 0
    assert_select "button", text: /Remove/, count: 0

    get staff_users_url(host: ADMIN)
    assert_equal [ "People" ], css_select("nav[aria-label='People and access'] a").map { |tab| tab.text.strip }
    assert_select "button", text: "Add person", count: 0
  end

  test "hides people from a non-staff portal member" do
    sign_out
    sign_in_as platform_users(:one)

    get staff_users_url
    assert_redirected_to staff_login_url(host: ADMIN)
  end
  test "recent sign-ups filter includes the seven day boundary and persists in sheet links" do
    travel_to Time.zone.local(2030, 1, 2, 12) do
      sign_in_as platform_users(:staff)
      recent = Platform::User.create!(first_name: "Boundary", last_name: "Recent", email: "recent@example.test", password: "password", created_at: 7.days.ago)
      old = Platform::User.create!(first_name: "Outside", last_name: "Old", email: "old@example.test", password: "password", created_at: 7.days.ago - 1.second)
      get staff_users_path(created: "7d")
      assert_response :success
      assert_select "main", text: /Boundary Recent/
      assert_select "main", text: /Outside Old/, count: 0
      assert_select "a[href=?]", staff_users_path(record: recent.id, created: "7d")
      get staff_users_path
      assert_select "main", text: /Outside Old/
    end
  end
end
