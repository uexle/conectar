require "test_helper"

class StaffGroupsControllerTest < ActionDispatch::IntegrationTest
  setup do
    host! "admin.conectar.localhost"
    sign_in_as platform_users(:staff)
  end

  test "lists groups and creates one from the modal" do
    get staff_groups_url

    assert_response :success
    assert_select "title", text: "Groups · conectar"
    assert_select "td", text: "admins"
    assert_select "aside a[href=?]", staff_groups_path, text: /Groups/
    assert_select "form[action=?]", staff_groups_path

    post staff_groups_url(host: "admin.conectar.localhost"), params: { platform_group: { identifier: "billing", restricted: "0" } }

    group = Platform::Group.find_by!(identifier: "billing")
    assert_redirected_to staff_group_url(group, host: "admin.conectar.localhost")
    follow_redirect!
    assert_select "dd", text: "billing"
  end

  test "keeps a seeded group" do
    group = Platform::Group.find_by!(identifier: "admins")

    delete staff_group_url(group, host: "admin.conectar.localhost")

    assert_redirected_to staff_group_url(group, host: "admin.conectar.localhost")
    assert Platform::Group.exists?(group.id)
  end
end
