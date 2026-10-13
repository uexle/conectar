require "test_helper"

class Api::RolesControllerTest < ActionDispatch::IntegrationTest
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

  test "lists creates shows patches permissions omit versus empty" do
    headers = owner_headers

    get "/api/roles", headers: headers, as: :json
    assert_response :success
    owner = json_data.find { |row| row["identifier"] == "owner" }
    member = json_data.find { |row| row["identifier"] == "member" }
    assert_equal "Owner", owner["name"]
    assert member
    refute owner.key?("permissions")
    refute owner.key?("id")

    get "/api/roles/owner", headers: headers, as: :json
    assert_response :success
    assert_equal "owner", json_data["identifier"]
    star = json_data["permissions"].find { |tuple| tuple["resource"] == "*" }
    assert_equal "*", star["project"]
    assert_equal "manage", star["action"]
    assert_equal "all", star["scope"]

    post "/api/roles", params: { data: {} }, headers: headers, as: :json
    assert_response :unprocessable_content

    post "/api/roles",
         params: { data: { name: "Editor", identifier: "owner" } },
         headers: headers, as: :json
    assert_response :created
    assert_equal "Editor", json_data["name"]
    assert_match(/\A[a-z0-9]{12}\z/, json_data["identifier"])
    refute_equal "owner", json_data["identifier"]
    assert_equal [], json_data["permissions"]
    created = json_data["identifier"]

    patch "/api/roles/#{created}",
          params: { data: {
            permissions: [
              { project: "*", resource: "users", action: "read", scope: "own" }
            ]
          } },
          headers: headers, as: :json
    assert_response :success
    assert_equal(
      [ { "project" => "*", "resource" => "users", "action" => "read", "scope" => "own" } ],
      json_data["permissions"]
    )

    patch "/api/roles/#{created}",
          params: { data: { name: "Reader" } },
          headers: headers, as: :json
    assert_response :success
    assert_equal "Reader", json_data["name"]
    assert_equal "users", json_data["permissions"].first["resource"]

    patch "/api/roles/#{created}",
          params: { data: { permissions: [] } },
          headers: headers, as: :json
    assert_response :success
    assert_equal [], json_data["permissions"]

    delete "/api/roles/#{created}", headers: headers, as: :json
    assert_response :no_content

    get "/api/roles/zzzzzzzzzzzz", headers: headers, as: :json
    assert_response :not_found
  end

  test "forbids seed deletes escalation and missing roles permission" do
    created = nil
    headers = owner_headers
    post "/api/roles", params: { data: { name: "Clerk role" } }, headers: headers, as: :json
    created = json_data["identifier"]

    Tenancy::Record.with_tenant("acme") do
      clerk = Organizations::User.create!(
        first_name: "Clerk", last_name: "Role", email: "roler@example.com", password: "password",
        skip_default_group: true
      )
      grant_api!(clerk, %w[ read ])
      grant_roles!(clerk, %w[ manage ], scope: "own")
      role = Organizations::Role.find_by!(identifier: created)
      group = Organizations::Group.create!(name: "Clerk crew")
      group.group_roles.create!(role:)
      clerk.memberships.create!(group:)
      bare = Organizations::User.create!(
        first_name: "Bare", last_name: "Api", email: "rolbare@example.com", password: "password",
        skip_default_group: true
      )
      grant_api!(bare, %w[ read ])
    end

    clerk_headers = bearer_header(issue_token("roler@example.com"))
    patch "/api/roles/#{created}",
          params: { data: {
            permissions: [
              { project: "*", resource: "*", action: "manage", scope: "all" }
            ]
          } },
          headers: clerk_headers, as: :json
    assert_response :unprocessable_content
    assert_equal "validation", json_error["code"]

    get "/api/roles/owner", headers: clerk_headers, as: :json
    assert_response :not_found

    delete "/api/roles/owner", headers: headers, as: :json
    assert_response :unprocessable_content
    delete "/api/roles/member", headers: headers, as: :json
    assert_response :unprocessable_content

    bare_headers = bearer_header(issue_token("rolbare@example.com"))
    get "/api/roles", headers: bare_headers, as: :json
    assert_response :forbidden
  end

  test "refuses emptying a stronger role" do
    Tenancy::Record.with_tenant("acme") do
      clerk = Organizations::User.create!(
        first_name: "Clerk", last_name: "All", email: "roleall@example.com", password: "password",
        skip_default_group: true
      )
      grant_api!(clerk, %w[ read ])
      grant_roles!(clerk, %w[ manage ], scope: "all")
    end

    patch "/api/roles/owner",
          params: { data: { permissions: [] } },
          headers: bearer_header(issue_token("roleall@example.com")),
          as: :json
    assert_response :unprocessable_content
    assert_equal "validation", json_error["code"]

    Tenancy::Record.with_tenant("acme") do
      assert Organizations::Role.find_by!(identifier: "owner").permissions.exists?(resource: "*")
    end
  end

  private
  def owner_headers
    bearer_header(issue_token(platform_users(:one).email))
  end

  def grant_roles!(user, actions, scope: "own")
    suffix = SecureRandom.hex(4)
    role = Organizations::Role.create!(name: "Roles #{actions.join}-#{suffix}")
    actions.each do |action|
      role.permissions.create!(project: "*", resource: "roles", action: action, scope: scope)
    end
    group = Organizations::Group.create!(name: "Roles #{actions.join}-#{suffix}")
    group.group_roles.create!(role:)
    user.memberships.create!(group:)
  end
end
