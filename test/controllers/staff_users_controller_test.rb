require "test_helper"

class StaffUsersControllerTest < ActionDispatch::IntegrationTest
  setup do
    host! "admin.conectar.localhost"
    sign_in_as platform_users(:staff)
  end

  test "lists users and creates one from the modal" do
    get staff_users_url

    assert_response :success
    assert_select "title", text: "Users · conectar"
    assert_select "aside a[data-nav-key=access][href=?][aria-current=page]", staff_users_path, text: /People and access/
    assert_select "input[name=?]", "platform_user[password]"

    assert_difference -> { Platform::User.count }, +1 do
      post staff_users_url(host: "admin.conectar.localhost"), params: {
        platform_user: {
          first_name: "Ada",
          last_name: "Lovelace",
          email: "ada-staff@example.com",
          password: "password",
          password_confirmation: "password"
        },
        formable_surface: "modal"
      }, as: :turbo_stream
    end

    user = Platform::User.find_by!(email: "ada-staff@example.com")
    assert_response :success
    assert user.groups.exists?(identifier: "users")
    assert user.authenticate("password")
  end

  test "creates a user without a password and shows the credential states on the record" do
    assert_difference -> { Platform::User.count }, +1 do
      post staff_users_url(host: "admin.conectar.localhost"), params: {
        platform_user: {
          first_name: "Ada", last_name: "Lovelace", email: "nopass-staff@example.com",
          password: "", password_confirmation: ""
        },
        formable_surface: "modal"
      }, as: :turbo_stream
    end

    user = Platform::User.find_by!(email: "nopass-staff@example.com")
    assert_nil user.password_digest
    get staff_user_url(user, host: "admin.conectar.localhost")
    assert_select "div", text: "Not set"
    assert_select "div", text: "Not verified"

    get staff_user_url(platform_users(:one), host: "admin.conectar.localhost")
    assert_select "div", text: "Set"
  end

  test "defining a password for a user without one revokes that user's sessions" do
    user = Platform::User.create!(first_name: "Ada", last_name: "Lovelace", email: "nopass-edit@example.com")
    session = user.sessions.create!

    patch staff_user_url(user, host: "admin.conectar.localhost"), params: {
      platform_user: { password: "new-password", password_confirmation: "new-password" }
    }

    assert_redirected_to staff_user_url(user, host: "admin.conectar.localhost")
    assert user.reload.authenticate("new-password")
    assert_not Platform::Session.exists?(session.id)
  end

  test "edit shows the email read-only and ignores a forged email on update" do
    user = platform_users(:one)

    get edit_staff_user_url(user, host: "admin.conectar.localhost")

    assert_response :success
    assert_select "input[name=?]", "platform_user[first_name]"
    assert_select "input[name=?]", "platform_user[email]", false
    assert_select ".input", text: user.email

    patch staff_user_url(user, host: "admin.conectar.localhost"), params: {
      platform_user: { first_name: "Ada", email: "ada-forged@example.com" }
    }

    assert_redirected_to staff_user_url(user, host: "admin.conectar.localhost")
    assert_equal "Ada", user.reload.first_name
    assert_equal "one@example.com", user.email
  end

  test "updates the name and keeps the password" do
    user = platform_users(:one)

    patch staff_user_url(user, host: "admin.conectar.localhost"), params: {
      platform_user: {
        first_name: "Ada",
        last_name: user.last_name,
        email: user.email,
        password: "",
        password_confirmation: ""
      }
    }

    assert_redirected_to staff_user_url(user, host: "admin.conectar.localhost")
    assert_equal I18n.t("flash.updated"), flash[:notice]
    assert_equal "Ada", user.reload.first_name
    assert user.authenticate("password")
  end


  test "refuses to destroy a user who still has an organization" do
    organization = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Acme",
      slug: "acmestaffuser"
    )
    assert organization.persisted?
    user = platform_users(:one)

    assert_no_difference -> { Platform::User.count } do
      delete staff_user_url(user, host: "admin.conectar.localhost")
    end

    assert_redirected_to staff_user_url(user, host: "admin.conectar.localhost")
    assert user.reload.persisted?
  end

  test "does not destroy the signed-in staff user" do
    staff = platform_users(:staff)

    assert_no_difference -> { Platform::User.count } do
      delete staff_user_url(staff, host: "admin.conectar.localhost")
    end

    assert_redirected_to staff_user_url(staff, host: "admin.conectar.localhost")
    assert_equal [ "You cannot delete your own account here." ], flash[:alert]
  end

  test "lists the user's groups in name order" do
    user = platform_users(:one)
    alpha = Platform::Group.create!(name: "Alpha")
    user.memberships.create!(group: alpha)
    users = Platform::Group.find_by!(identifier: "users")

    get staff_user_url(user, host: "admin.conectar.localhost")

    assert_response :success
    assert_equal [ "Alpha", "Users" ], css_select("ul[role=list] a").map(&:text)
    assert_select "a[href=?]", staff_group_path(alpha), text: "Alpha"
    assert_select "a[href=?]", staff_group_path(users), text: "Users"
    assert_select "input[type=checkbox]", count: 0
    assert_select "[data-relation-list-target=query]", count: 0
  end

  test "omits groups when the staff member cannot read them" do
    group = Platform::Group.create!(name: "Readers", restricted: true)
    role = Platform::Role.create!(name: "User reader")
    role.permissions.create!(resource: "platform_users", action: "read")
    group.group_roles.create!(role:)
    reader = Platform::User.create!(
      first_name: "Read", last_name: "Er", email: "reader-staff@example.com",
      password: "password", skip_default_group: true
    )
    Platform::Membership.grant_restricted!(platform_user: reader, group:)

    sign_out
    sign_in_as reader
    get staff_user_url(platform_users(:one), host: "admin.conectar.localhost")

    assert_response :success
    assert_select "h2", text: "Groups", count: 0
  end

  test "hides destroy on the signed-in staff user's show" do
    staff = platform_users(:staff)

    get staff_user_url(staff, host: "admin.conectar.localhost")

    assert_response :success
    assert_select "button", text: "Delete", count: 0
  end

  test "hides users from a non-staff portal member" do
    sign_out
    sign_in_as platform_users(:one)

    get staff_users_url
    assert_redirected_to staff_login_url(host: "admin.conectar.localhost")
  end
end
