require "test_helper"

class TenantUsersControllerTest < ActionDispatch::IntegrationTest
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    host! tenant_host
  end

  teardown do
    sign_out
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "lists users for an owner and hides them from a member" do
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Ada", last_name: "Lovelace", email: "ada-list@example.com", password: "password")
    end
    sign_in_tenant

    get tenant_users_url(host: tenant_host)
    assert_response :success
    assert_select "title", text: "Users · conectar"
    assert_select "aside a[data-nav-key=access][href=?][aria-current=page]", tenant_users_path, text: /People and access/
    assert_select "td", text: platform_users(:one).email
    assert_select "button[aria-label=?]", "Actions"
    assert_select "a[aria-label=?]", "Edit"
    assert_select "a[aria-label=?]", "Open", count: 0
    assert_select "tr[aria-label=?][tabindex=0]", "Open"

    delete tenant_logout_url(host: tenant_host)
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
    end
    post tenant_login_url(host: tenant_host), params: { email: "member@example.com", password: "password" }

    get tenant_root_url(host: tenant_host)
    assert_select "aside a[href=?]", tenant_users_path, count: 0

    get tenant_users_url(host: tenant_host)
    assert_response :forbidden
  end

  test "creates a user from the modal and keeps password on blank edit" do
    sign_in_tenant

    post tenant_users_url(host: tenant_host),
      params: {
        organizations_user: {
          first_name: "Ada",
          last_name: "Lovelace",
          email: "ada-tenant@example.com",
          password: "password",
          password_confirmation: "password"
        },
        formable_surface: "modal"
      },
      as: :turbo_stream

    user = Tenancy::Record.with_tenant("acme") { Organizations::User.find_by!(email: "ada-tenant@example.com") }
    assert_response :success
    assert_equal [ "members" ], Tenancy::Record.with_tenant("acme") { user.groups.map(&:identifier) }

    patch tenant_user_url(id: user.id, host: tenant_host),
      params: {
        organizations_user: {
          first_name: "Augusta",
          last_name: "Lovelace",
          email: "ada-tenant@example.com",
          password: "",
          password_confirmation: ""
        }
      }
    assert_redirected_to tenant_user_url(id: user.id, host: tenant_host)
    Tenancy::Record.with_tenant("acme") do
      user.reload
      assert_equal "Augusta", user.first_name
      assert user.authenticate("password")
    end
  end

  test "creates a user without a password and shows the credential states on the record" do
    sign_in_tenant

    post tenant_users_url(host: tenant_host),
      params: {
        organizations_user: {
          first_name: "Ada", last_name: "Lovelace", email: "nopass-tenant@example.com",
          password: "", password_confirmation: ""
        },
        formable_surface: "modal"
      },
      as: :turbo_stream
    assert_response :success

    user = Tenancy::Record.with_tenant("acme") { Organizations::User.find_by!(email: "nopass-tenant@example.com") }
    assert_nil user.password_digest
    get tenant_user_url(id: user.id, host: tenant_host)
    assert_select "span", text: "Password status"
    assert_select "div", text: "Not set"
    assert_select "div", text: "Not verified"

    owner = Tenancy::Record.with_tenant("acme") { Organizations::User.find_by!(email: platform_users(:one).email) }
    get tenant_user_url(id: owner.id, host: tenant_host)
    assert_select "div", text: "Set"
  end

  test "defining a password for a user without one revokes that user's sessions" do
    sign_in_tenant
    user, session = Tenancy::Record.with_tenant("acme") do
      created = Organizations::User.create!(first_name: "Ada", last_name: "Lovelace", email: "nopass-edit@example.com")
      [ created, created.sessions.create! ]
    end

    patch tenant_user_url(id: user.id, host: tenant_host),
      params: { organizations_user: { password: "new-password", password_confirmation: "new-password" } }

    assert_redirected_to tenant_user_url(id: user.id, host: tenant_host)
    Tenancy::Record.with_tenant("acme") do
      assert user.reload.authenticate("new-password")
      assert_not Organizations::Session.exists?(session.id)
    end
  end

  test "modal update listing toolbar stays on the collection" do
    sign_in_tenant
    user = Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(
        first_name: "Ada", last_name: "Lovelace",
        email: "ada-listing@example.com", password: "password"
      )
    end

    patch tenant_user_url(id: user.id, host: tenant_host),
      params: {
        organizations_user: {
          first_name: "Augusta",
          last_name: "Lovelace",
          email: "ada-listing@example.com",
          password: "",
          password_confirmation: ""
        },
        formable_surface: "modal"
      },
      as: :turbo_stream

    assert_response :success
    collection = tenant_users_path
    member = tenant_user_path(id: user.id)
    assert_includes response.body, "#{collection}?dir=desc"
    assert_includes response.body, %(action="#{collection}")
    assert_not_includes response.body, "#{member}?"
  end

  test "lists the user's visible groups in name order" do
    sign_in_tenant
    user, alpha_id, bravo_id = Tenancy::Record.with_tenant("acme") do
      alpha = Organizations::Group.create!(name: "Alpha")
      bravo = Organizations::Group.create!(name: "Bravo")
      person = Organizations::User.create!(
        first_name: "Ada", last_name: "Lovelace",
        email: "ada-groups@example.com", password: "password",
        skip_default_group: true
      )
      person.memberships.create!(group: bravo)
      person.memberships.create!(group: alpha)
      [ person, alpha.id, bravo.id ]
    end

    get tenant_user_url(id: user.id, host: tenant_host)

    assert_response :success
    assert_equal [ "Alpha", "Bravo" ], css_select("ul[role=list] a").map(&:text)
    assert_select "a[href=?]", tenant_group_path(id: alpha_id), text: "Alpha"
    assert_select "a[href=?]", tenant_group_path(id: bravo_id), text: "Bravo"
    assert_select "input[type=checkbox]", count: 0
    assert_select "[data-relation-list-target=query]", count: 0
  end

  test "hides groups the actor cannot read" do
    actor, person = Tenancy::Record.with_tenant("acme") do
      role = Organizations::Role.create!(name: "Crew reader")
      role.permissions.create!(project: "*", resource: "users", action: "read", scope: "own")
      role.permissions.create!(project: "*", resource: "groups", action: "read", scope: "own")
      crew = Organizations::Group.create!(name: "Crew")
      crew.group_roles.create!(role:)
      vault = Organizations::Group.create!(name: "Vault")
      reader = Organizations::User.create!(
        first_name: "Rea", last_name: "Der", email: "crew-reader@example.com",
        password: "password", skip_default_group: true
      )
      reader.memberships.create!(group: crew)
      member = Organizations::User.create!(
        first_name: "Vera", last_name: "Shared", email: "vera-shared@example.com",
        password: "password", skip_default_group: true
      )
      member.memberships.create!(group: crew)
      member.memberships.create!(group: vault)
      [ reader, member ]
    end

    post tenant_login_url(host: tenant_host), params: { email: actor.email, password: "password" }
    get tenant_user_url(id: person.id, host: tenant_host)

    assert_response :success
    assert_select "a", text: "Crew"
    assert_select "a", text: "Vault", count: 0
  end

  test "omits the group list without groups read" do
    actor, person = Tenancy::Record.with_tenant("acme") do
      role = Organizations::Role.create!(name: "User reader")
      role.permissions.create!(project: "*", resource: "users", action: "read", scope: "all")
      readers = Organizations::Group.create!(name: "Readers")
      readers.group_roles.create!(role:)
      reader = Organizations::User.create!(
        first_name: "Rea", last_name: "Der", email: "user-reader@example.com",
        password: "password", skip_default_group: true
      )
      reader.memberships.create!(group: readers)
      member = Organizations::User.create!(
        first_name: "Mem", last_name: "Ber", email: "listed-member@example.com", password: "password"
      )
      [ reader, member ]
    end

    post tenant_login_url(host: tenant_host), params: { email: actor.email, password: "password" }
    get tenant_user_url(id: person.id, host: tenant_host)

    assert_response :success
    assert_select "h2", text: "Groups", count: 0
  end

  test "shows an empty group list when the user has no memberships" do
    sign_in_tenant
    user = Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(
        first_name: "Lon", last_name: "Er", email: "no-groups@example.com",
        password: "password", skip_default_group: true
      )
    end

    get tenant_user_url(id: user.id, host: tenant_host)

    assert_response :success
    assert_select "h2", text: "Groups"
    assert_select "ul[role=list] a", count: 0
    assert_select "ul[role=list]", text: "This user does not belong to any group yet."
  end

  test "does not list groups on the edit page" do
    sign_in_tenant
    user = Tenancy::Record.with_tenant("acme") do
      Organizations::User.find_by!(email: platform_users(:one).email)
    end

    get edit_tenant_user_url(id: user.id, host: tenant_host)

    assert_response :success
    assert_select "h2", text: "Groups", count: 0
  end

  test "edit shows the email read-only and ignores a forged email on update" do
    sign_in_tenant
    user = Tenancy::Record.with_tenant("acme") do
      Organizations::User.find_by!(email: platform_users(:one).email)
    end

    get edit_tenant_user_url(id: user.id, host: tenant_host)

    assert_response :success
    assert_select "input[name=?]", "organizations_user[first_name]"
    assert_select "input[name=?]", "organizations_user[email]", false
    assert_select ".input", text: "one@example.com"

    patch tenant_user_url(id: user.id, host: tenant_host),
      params: { organizations_user: { first_name: "Ada", email: "ada-forged@example.com" } }

    assert_redirected_to tenant_user_url(id: user.id, host: tenant_host)
    Tenancy::Record.with_tenant("acme") do
      user.reload
      assert_equal "Ada", user.first_name
      assert_equal "one@example.com", user.email
    end
  end

  test "refuses to destroy the last owner or the current user" do
    sign_in_tenant
    owner_id = Tenancy::Record.with_tenant("acme") do
      Organizations::User.find_by!(email: platform_users(:one).email).id
    end

    assert_no_difference -> { Tenancy::Record.with_tenant("acme") { Organizations::User.count } } do
      delete tenant_user_url(id: owner_id, host: tenant_host)
    end
    assert_redirected_to tenant_user_url(id: owner_id, host: tenant_host)

    member_id = Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(
        first_name: "Mem",
        last_name: "Ber",
        email: "member-del@example.com",
        password: "password"
      ).id
    end

    assert_difference -> { Tenancy::Record.with_tenant("acme") { Organizations::User.count } }, -1 do
      delete tenant_user_url(id: member_id, host: tenant_host)
    end
    assert_redirected_to tenant_users_url(host: tenant_host)
  end

  test "hides new at the test plan cap and keeps it on standard" do
    sign_in_tenant
    Tenancy::Record.with_tenant("acme") do
      remaining = Organizations::User::PLAN_LIMIT - Organizations::User.count
      remaining.times do |index|
        Organizations::User.create!(
          first_name: "User",
          last_name: index.to_s,
          email: "cap#{index}@example.com",
          password: "password"
        )
      end
    end

    get tenant_users_url(host: tenant_host)
    assert_select "button", text: "New", count: 0

    Platform::Organization.find_by!(slug: "acme").update!(plan: "standard")
    get tenant_users_url(host: tenant_host)
    assert_select "button", text: "New"
  end

  # Orçamento exato (test/test_helpers/query_budget_test_helper.rb). Hoje cresce com os usuários: cada
  # linha chama `removable?` -> `sole_owner?` -> `memberships.exists?` (1 consulta por usuário da página
  # que não é o atual; a página tem 20). Dívida do R1: a contagem deve deixar de depender dos membros.
  # A #208 lê as permissões numa consulta só (25 → 22, 34 → 31).
  test "index query budget grows with the members on the page" do
    Tenancy::Record.with_tenant("acme") { seed_budget_members(10) }
    sign_in_tenant

    assert_queries_count(22) { get tenant_users_url(host: tenant_host) }
    assert_response :success

    # +10 membros, mas só 9 cabem na página de 20 (dono + 19).
    Tenancy::Record.with_tenant("acme") { seed_budget_members(10) }
    assert_queries_count(31) { get tenant_users_url(host: tenant_host) }
    assert_response :success
  end

  private
  def tenant_host = "acme.conectar.localhost"

  def sign_in_tenant
    post tenant_login_url(host: tenant_host), params: {
      email: platform_users(:one).email,
      password: "password"
    }
  end
end
