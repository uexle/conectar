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
    assert_select "aside a[href=?]", staff_users_path, text: /Users/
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
