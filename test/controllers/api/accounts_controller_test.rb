require "test_helper"

class Api::AccountsControllerTest < ActionDispatch::IntegrationTest
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    host! tenant_api_host
  end

  teardown do
    sign_out
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "reports password_set and email_verified for the actor" do
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.find_by!(email: platform_users(:one).email).verify_email!
    end

    get "/api/account", headers: bearer_header(issue_token(platform_users(:one).email)), as: :json

    assert_response :success
    assert_equal true, json_data["password_set"]
    assert_equal true, json_data["email_verified"]
  end

  test "shows and patches the actor without users permission" do
    Tenancy::Record.with_tenant("acme") do
      user = Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
      grant_api!(user, %w[ read update ])
    end
    headers = bearer_header(issue_token("member@example.com"))

    get "/api/account", headers: headers, as: :json
    assert_response :success
    assert_equal "member@example.com", json_data["email"]
    assert_equal "system", json_data["appearance"]
    assert_includes json_data["group_identifiers"], "members"
    refute json_data.key?("password_digest")
    refute json_data.key?("password")
    refute json_data.key?("password_challenge")

    patch "/api/account",
          params: { data: { first_name: "Memb", email: "member@example.com", locale: "pt-BR" } },
          headers: headers, as: :json
    assert_response :success
    assert_equal "Memb", json_data["first_name"]
    assert_equal "member@example.com", json_data["email"]
    assert_equal "pt-BR", json_data["locale"]
    assert_equal "Ber", json_data["last_name"]
  end

  test "refuses a different email and keeps it when omitted" do
    headers = bearer_header(issue_token(platform_users(:one).email))

    patch "/api/account",
          params: { data: { first_name: "Same", email: "another@example.com" } },
          headers: headers, as: :json
    assert_response :unprocessable_content
    assert_equal "validation", json_error["code"]
    assert_includes json_error.dig("fields", "email"), "cannot be changed"

    patch "/api/account", params: { data: { first_name: "Same" } }, headers: headers, as: :json
    assert_response :success
    assert_equal platform_users(:one).email, json_data["email"]
    assert_equal "Same", json_data["first_name"]
  end

  test "requires password_challenge to change password and keeps it when omitted" do
    headers = bearer_header(issue_token(platform_users(:one).email))

    patch "/api/account",
          params: { data: { password: "new-password", password_confirmation: "new-password" } },
          headers: headers, as: :json
    assert_response :unprocessable_content

    patch "/api/account",
          params: { data: { password: "new-password", password_confirmation: "new-password", password_challenge: "password" } },
          headers: headers, as: :json
    assert_response :success
    Tenancy::Record.with_tenant("acme") do
      assert Organizations::User.find_by!(email: platform_users(:one).email).authenticate("new-password")
    end
  end
end
