require "test_helper"

class Api::GroupsControllerTest < ActionDispatch::IntegrationTest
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

  test "lists creates shows patches seeds and ignores identifier write" do
    headers = owner_headers

    get "/api/groups", headers: headers, as: :json
    assert_response :success
    owners = json_data.find { |row| row["identifier"] == "owners" }
    members = json_data.find { |row| row["identifier"] == "members" }
    assert_equal "Owners", owners["name"]
    assert members
    refute owners.key?("member_ids")
    refute owners.key?("id")
    assert_equal 25, response.parsed_body.dig("meta", "per_page")

    get "/api/groups/owners", headers: headers, as: :json
    assert_response :success
    assert_equal "owners", json_data["identifier"]
    assert_includes json_data["member_ids"], owner_id
    assert_equal [ "owner" ], json_data["role_identifiers"]

    post "/api/groups", params: { data: {} }, headers: headers, as: :json
    assert_response :unprocessable_content
    assert_equal "validation", json_error["code"]

    post "/api/groups",
         params: { data: { name: "Crew", identifier: "owners" } },
         headers: headers, as: :json
    assert_response :created
    assert_equal "Crew", json_data["name"]
    assert_match(/\A[a-z0-9]{12}\z/, json_data["identifier"])
    refute_equal "owners", json_data["identifier"]
    assert_equal [], json_data["member_ids"]
    assert_equal [], json_data["role_identifiers"]
    created = json_data["identifier"]

    patch "/api/groups/#{created}",
          params: { data: { name: "Desk" } },
          headers: headers, as: :json
    assert_response :success
    assert_equal "Desk", json_data["name"]
    assert_equal [], json_data["member_ids"]

    delete "/api/groups/#{created}", headers: headers, as: :json
    assert_response :no_content

    get "/api/groups/zzzzzzzzzzzz", headers: headers, as: :json
    assert_response :not_found
  end

  test "round-trips member_ids under users own without dropping current members" do
    ids = Tenancy::Record.with_tenant("acme") do
      role = Organizations::Role.create!(name: "Crew lead")
      role.permissions.create!(project: "*", resource: "groups", action: "manage", scope: "own")
      role.permissions.create!(project: "*", resource: "users", action: "read", scope: "own")
      group = Organizations::Group.create!(name: "Crew")
      group.group_roles.create!(role:)
      peer = Organizations::User.create!(
        first_name: "Peer", last_name: "Mate", email: "peer@example.com", password: "password",
        skip_default_group: true
      )
      editor = Organizations::User.create!(
        first_name: "Ed", last_name: "Itor", email: "editor@example.com", password: "password",
        skip_default_group: true
      )
      grant_api!(editor, %w[ read ])
      owner = Organizations::User.find_by!(email: platform_users(:one).email)
      outsider = Organizations::User.create!(
        first_name: "Out", last_name: "Sider", email: "crewout@example.com", password: "password"
      )
      group.replace_members!([ editor.id, peer.id, owner.id ], actor: owner)
      {
        group: group.identifier,
        editor: editor.id,
        peer: peer.id,
        owner: owner.id,
        outsider: outsider.id,
        role: role.identifier
      }
    end
    headers = bearer_header(issue_token("editor@example.com"))

    get "/api/groups/#{ids[:group]}", headers: headers, as: :json
    assert_response :success
    assert_equal [ ids[:editor], ids[:owner], ids[:peer] ].sort, json_data["member_ids"]
    assert_equal [ ids[:role] ], json_data["role_identifiers"]

    patch "/api/groups/#{ids[:group]}",
          params: { data: { member_ids: json_data["member_ids"] } },
          headers: headers, as: :json
    assert_response :success
    assert_equal [ ids[:editor], ids[:owner], ids[:peer] ].sort, json_data["member_ids"]

    Tenancy::Record.with_tenant("acme") do
      group = Organizations::Group.find_by!(identifier: ids[:group])
      assert_equal [ ids[:editor], ids[:owner], ids[:peer] ].sort, group.organizations_user_ids.map(&:to_i).sort
    end

    patch "/api/groups/#{ids[:group]}",
          params: { data: { member_ids: json_data["member_ids"] + [ ids[:outsider] ] } },
          headers: headers, as: :json
    assert_response :unprocessable_content
    Tenancy::Record.with_tenant("acme") do
      group = Organizations::Group.find_by!(identifier: ids[:group])
      assert_not group.organizations_users.exists?(ids[:outsider])
    end
  end

  test "omits keep links, empty custom members, forbids seeds and escalation" do
    created = nil
    Tenancy::Record.with_tenant("acme") do
      clerk = Organizations::User.create!(
        first_name: "Clerk", last_name: "User", email: "clerk@example.com", password: "password",
        skip_default_group: true
      )
      grant_api!(clerk, %w[ read ])
      grant_groups!(clerk, %w[ read ])
      bare = Organizations::User.create!(
        first_name: "Bare", last_name: "Api", email: "bare@example.com", password: "password",
        skip_default_group: true
      )
      grant_api!(bare, %w[ read ])
    end
    headers = owner_headers

    post "/api/groups", params: { data: { name: "Desk" } }, headers: headers, as: :json
    created = json_data["identifier"]
    owner = owner_id

    patch "/api/groups/#{created}",
          params: { data: { member_ids: [ owner ], role_identifiers: [ "member" ] } },
          headers: headers, as: :json
    assert_response :success
    assert_equal [ owner ], json_data["member_ids"]
    assert_equal [ "member" ], json_data["role_identifiers"]

    patch "/api/groups/#{created}",
          params: { data: { name: "Office" } },
          headers: headers, as: :json
    assert_response :success
    assert_equal "Office", json_data["name"]
    assert_equal [ owner ], json_data["member_ids"]
    assert_equal [ "member" ], json_data["role_identifiers"]

    patch "/api/groups/#{created}",
          params: { data: { member_ids: [] } },
          headers: headers, as: :json
    assert_response :success
    assert_equal [], json_data["member_ids"]
    assert_equal [ "member" ], json_data["role_identifiers"]

    patch "/api/groups/#{created}",
          params: { data: { role_identifiers: [] } },
          headers: headers, as: :json
    assert_response :success
    assert_equal [], json_data["role_identifiers"]

    patch "/api/groups/owners",
          params: { data: { member_ids: [] } },
          headers: headers, as: :json
    assert_response :unprocessable_content
    assert_equal "validation", json_error["code"]

    patch "/api/groups/#{created}",
          params: { data: { role_identifiers: [ "missingrole" ] } },
          headers: headers, as: :json
    assert_response :unprocessable_content

    clerk_headers = bearer_header(issue_token("clerk@example.com"))
    get "/api/groups/owners", headers: clerk_headers, as: :json
    assert_response :not_found

    patch "/api/groups/#{created}",
          params: { data: { role_identifiers: [ "owner" ] } },
          headers: clerk_headers, as: :json
    assert_response :forbidden

    Tenancy::Record.with_tenant("acme") do
      clerk = Organizations::User.find_by!(email: "clerk@example.com")
      grant_groups!(clerk, %w[ manage ], scope: "own")
      group = Organizations::Group.find_by!(identifier: created)
      group.memberships.find_or_create_by!(organizations_user_id: clerk.id)
    end
    patch "/api/groups/#{created}",
          params: { data: { role_identifiers: [ "owner" ] } },
          headers: clerk_headers, as: :json
    assert_response :unprocessable_content

    delete "/api/groups/owners", headers: headers, as: :json
    assert_response :unprocessable_content
    delete "/api/groups/members", headers: headers, as: :json
    assert_response :unprocessable_content

    bare_headers = bearer_header(issue_token("bare@example.com"))
    get "/api/groups", headers: bare_headers, as: :json
    assert_response :forbidden
  end

  private
  def owner_headers
    bearer_header(issue_token(platform_users(:one).email))
  end

  def owner_id
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.find_by!(email: platform_users(:one).email).id
    end
  end

  def grant_groups!(user, actions, scope: "own")
    suffix = SecureRandom.hex(4)
    role = Organizations::Role.create!(name: "Groups #{actions.join}-#{suffix}")
    actions.each do |action|
      role.permissions.create!(project: "*", resource: "groups", action: action, scope: scope)
    end
    group = Organizations::Group.create!(name: "Groups #{actions.join}-#{suffix}")
    group.group_roles.create!(role:)
    user.memberships.create!(group:)
  end
end
