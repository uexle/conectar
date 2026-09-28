require "test_helper"

class StaffUsersControllerTest < ActionDispatch::IntegrationTest
  setup { host! "admin.conectar.localhost" }

  test "does not destroy the signed-in staff user" do
    staff = platform_users(:staff)
    sign_in_as staff

    delete staff_user_url(staff, host: "admin.conectar.localhost")

    assert_redirected_to staff_user_url(staff, host: "admin.conectar.localhost")
    assert_equal [ "You cannot delete your own account here." ], flash[:alert]
    assert Platform::User.exists?(staff.id)
  end

  test "hides destroy on the signed-in staff user's show" do
    staff = platform_users(:staff)
    sign_in_as staff

    get staff_user_url(staff, host: "admin.conectar.localhost")

    assert_response :success
    assert_select "button", text: "Delete", count: 0
  end
end
