require "test_helper"

class Api::UsersControllerTest < ActionDispatch::IntegrationTest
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

  test "lists creates shows patches and omits secrets" do
    headers = owner_headers

    get "/api/users", headers: headers, as: :json
    assert_response :success
    owner_row = json_data.find { |row| row["email"] == platform_users(:one).email }
    assert owner_row
    refute owner_row.key?("password_digest")
    refute owner_row.key?("password")
    assert owner_row.key?("group_identifiers")
    refute owner_row.key?("locale")

    get "/api/users/#{owner_row["id"]}", headers: headers, as: :json
    assert_response :success
    assert_equal platform_users(:one).email, json_data["email"]
    refute json_data.key?("password_digest")
    refute json_data.key?("locale")

    post "/api/users",
         params: { data: {
           first_name: "Ada", last_name: "Lovelace", email: "ada@example.com",
           password: "password", password_confirmation: "password",
           skip_default_group: true, group_identifiers: [ "owners" ]
         } },
         headers: headers, as: :json
    assert_response :created
    assert_equal "ada@example.com", json_data["email"]
    assert_equal [ "members" ], json_data["group_identifiers"]
    refute json_data.key?("password_digest")
    id = json_data["id"]

    patch "/api/users/#{id}",
          params: { data: { first_name: "Augusta", password: "", password_confirmation: "" } },
          headers: headers, as: :json
    assert_response :success
    assert_equal "Augusta", json_data["first_name"]

    patch "/api/users/#{id}",
          params: { data: { first_name: "Augusta", email: "ada@example.com" } },
          headers: headers, as: :json
    assert_response :success
    assert_equal "ada@example.com", json_data["email"]

    patch "/api/users/#{id}",
          params: { data: { email: "other@example.com" } },
          headers: headers, as: :json
    assert_response :unprocessable_content
    assert_equal "validation", json_error["code"]
    assert_includes json_error.dig("fields", "email"), "cannot be changed"

    patch "/api/users/#{id}",
          params: { data: { email: platform_users(:one).email } },
          headers: headers, as: :json
    assert_response :unprocessable_content
    assert_equal [ "cannot be changed" ], json_error.dig("fields", "email")
    Tenancy::Record.with_tenant("acme") do
      assert Organizations::User.find(id).authenticate("password")
    end

    post "/api/users",
         params: { data: {
           first_name: "Ada", last_name: "Two", email: "ada@example.com",
           password: "password", password_confirmation: "password"
         } },
         headers: headers, as: :json
    assert_response :conflict
  end

  test "creates a user without a password and reports the credential booleans" do
    headers = owner_headers

    post "/api/users",
         params: { data: { first_name: "Nop", last_name: "Ass", email: "nopass@example.com" } },
         headers: headers, as: :json
    assert_response :created
    assert_equal false, json_data["password_set"]
    assert_equal false, json_data["email_verified"]

    get "/api/users/#{json_data["id"]}", headers: headers, as: :json
    assert_equal false, json_data["password_set"]

    get "/api/users", headers: headers, as: :json
    owner_row = json_data.find { |row| row["email"] == platform_users(:one).email }
    assert_equal true, owner_row["password_set"]
    assert_equal false, owner_row["email_verified"]
  end

  test "forbids members without users and refuses last owner self-delete and plan limit" do
    ids = Tenancy::Record.with_tenant("acme") do
      member = Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
      grant_api!(member, %w[ read ])
      clerk = Organizations::User.create!(first_name: "Clerk", last_name: "User", email: "clerk@example.com", password: "password")
      grant_api!(clerk, %w[ read ])
      grant_users!(clerk, %w[ read delete ])
      owner = Organizations::User.find_by!(email: platform_users(:one).email)
      { owner: owner.id, clerk: clerk.id }
    end
    member_headers = bearer_header(issue_token("member@example.com"))

    get "/api/users", headers: member_headers, as: :json
    assert_response :forbidden

    get "/api/account", headers: member_headers, as: :json
    assert_response :success

    Tenancy::Record.with_tenant("acme") do
      viewer = Organizations::User.create!(
        first_name: "Own", last_name: "Scope", email: "ownscope@example.com", password: "password",
        skip_default_group: true
      )
      grant_api!(viewer, %w[ read ])
      grant_users!(viewer, %w[ read ], scope: "own")
    end
    own_headers = bearer_header(issue_token("ownscope@example.com"))
    get "/api/users/#{ids[:owner]}", headers: own_headers, as: :json
    assert_response :not_found

    headers = owner_headers
    delete "/api/users/#{ids[:owner]}", headers: headers, as: :json
    assert_response :unprocessable_content

    clerk_headers = bearer_header(issue_token("clerk@example.com"))
    delete "/api/users/#{ids[:clerk]}", headers: clerk_headers, as: :json
    assert_response :unprocessable_content

    delete "/api/users/#{ids[:owner]}", headers: clerk_headers, as: :json
    assert_response :unprocessable_content

    singleton = Organizations::User.singleton_class
    singleton.alias_method :count_without_limit, :count
    singleton.define_method(:count) { Organizations::User::PLAN_LIMIT }
    post "/api/users",
         params: { data: {
           first_name: "Over", last_name: "Flow", email: "over@example.com",
           password: "password", password_confirmation: "password"
         } },
         headers: headers, as: :json
    assert_response :unprocessable_content
  ensure
    singleton = Organizations::User.singleton_class
    if singleton.method_defined?(:count_without_limit)
      singleton.alias_method :count, :count_without_limit
      singleton.remove_method :count_without_limit
    end
  end

  test "does not apply the user plan limit on the standard plan" do
    Platform::Organization.find_by!(slug: "acme").update!(plan: "standard")
    singleton = Organizations::User.singleton_class
    singleton.alias_method :count_without_limit, :count
    singleton.define_method(:count) { Organizations::User::PLAN_LIMIT }
    post "/api/users",
         params: { data: {
           first_name: "Over", last_name: "Flow", email: "over-std@example.com",
           password: "password", password_confirmation: "password"
         } },
         headers: owner_headers, as: :json
    assert_response :created
  ensure
    singleton = Organizations::User.singleton_class
    if singleton.method_defined?(:count_without_limit)
      singleton.alias_method :count, :count_without_limit
      singleton.remove_method :count_without_limit
    end
  end

  test "an API write is audited with the same action as the app and the api source" do
    Tenancy::Record.with_tenant("acme") { Organizations::AuditEvent.delete_all }

    post "/api/users",
         params: { data: { first_name: "Ada", last_name: "Lovelace", email: "ada@example.com", password: "password", password_confirmation: "password" } },
         headers: owner_headers, as: :json
    assert_response :created

    event = Tenancy::Record.with_tenant("acme") { Organizations::AuditEvent.find_by!(action: "user.created") }
    assert_equal "api", event.source
    assert_equal "One User (one@example.com)", event.actor_label
    assert_equal "Ada Lovelace (ada@example.com)", event.auditable_label
    assert_equal "[FILTERED]", event.diff["password_digest"]
    assert_no_match(/"password"/, event.to_json)
  end

  private
  def owner_headers
    bearer_header(issue_token(platform_users(:one).email))
  end

  def grant_users!(user, actions, scope: "all")
    suffix = SecureRandom.hex(4)
    role = Organizations::Role.create!(name: "Users #{actions.join}-#{suffix}")
    actions.each do |action|
      role.permissions.create!(project: "*", resource: "users", action: action, scope: scope)
    end
    group = Organizations::Group.create!(name: "Users #{actions.join}-#{suffix}")
    group.group_roles.create!(role:)
    user.memberships.create!(group:)
  end
end
