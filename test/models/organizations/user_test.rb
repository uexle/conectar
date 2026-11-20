require "test_helper"

class Organizations::UserTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  teardown do
    destroy_tenant "userorg", "otheruserorg"
    Platform::Organization.where(slug: %w[ userorg otheruserorg ]).delete_all
  end

  test "a password reset token works only in the tenant that issued it" do
    provision_organization(platform_users(:one), "userorg")
    provision_organization(platform_users(:two), "otheruserorg")
    user, token = Tenancy::Record.with_tenant("userorg") do
      user = Organizations::User.order(:id).first
      [ user, user.password_reset_token ]
    end

    Tenancy::Record.with_tenant("userorg") { assert_equal user, Organizations::User.find_by_password_reset_token(token) }
    Tenancy::Record.with_tenant("otheruserorg") do
      assert_equal user.id, Organizations::User.order(:id).first.id
      assert_nil Organizations::User.find_by_password_reset_token(token)
    end
  end

  test "a password reset token stops working once the password changes" do
    provision_organization(platform_users(:one), "userorg")
    Tenancy::Record.with_tenant("userorg") do
      user = Organizations::User.order(:id).first
      token = user.password_reset_token

      user.update!(password: "changed-password", password_confirmation: "changed-password")

      assert_nil Organizations::User.find_by_password_reset_token(token)
    end
  end

  test "downcases and strips email" do
    user = Organizations::User.new(email: " DOWNCASED@EXAMPLE.COM ")

    assert_equal "downcased@example.com", user.email
  end

  test "email is writable on create and immutable afterwards" do
    Tenancy::Record.create_tenant("userorg") do
      Organizations::Group.provision_identifier!("members", name: "Members")
      user = Organizations::User.create!(
        first_name: "Ada", last_name: "Lovelace", email: " ADA@Example.com ", password: "password"
      )
      assert_equal "ada@example.com", user.email
      user = user.class.find(user.id)

      assert user.update(first_name: "Augusta")
      assert user.update(email: " ADA@EXAMPLE.COM ")

      assert_not user.update(email: "other@example.com")
      assert_equal [ "cannot be changed" ], user.errors[:email]
      assert_equal "ada@example.com", user.reload.email

      user.email = "other@example.com"
      assert_not user.save(context: :account)
      assert user.errors.of_kind?(:email, :immutable)
    end
  end

  test "joins the default group on create" do
    Tenancy::Record.create_tenant("userorg") do
      Organizations::Group.provision_identifier!("members", name: "Members")
      user = Organizations::User.create!(
        first_name: "Ada",
        last_name: "Lovelace",
        email: "ada@example.com",
        password: "password"
      )

      assert_equal [ "members" ], user.groups.map(&:identifier)
    end
  end

  test "skip_default_group leaves the user without a membership" do
    Tenancy::Record.create_tenant("userorg") do
      user = Organizations::User.new(
        first_name: "Ada",
        last_name: "Lovelace",
        email: "ada@example.com",
        password: "password",
        skip_default_group: true
      )
      user.save!

      assert_empty user.groups
    end
  end

  test "is valid without a password and starts unverified" do
    Tenancy::Record.create_tenant("userorg") do
      user = Organizations::User.new(first_name: "Ada", last_name: "Lovelace", email: "nopass@example.com", skip_default_group: true)
      user.save!

      assert_nil user.reload.password_digest
      assert_not user.password_set?
      assert_not user.email_verified?
      assert_nil Organizations::User.authenticate_by(email: "nopass@example.com", password: "password")
    end
  end

  test "refuses to clear the password of an account that has one" do
    Tenancy::Record.create_tenant("userorg") do
      user = Organizations::User.create!(first_name: "Ada", last_name: "Lovelace", email: "keep@example.com",
                                         password: "password", skip_default_group: true)
      digest = user.password_digest

      assert_not user.update(password: nil)
      assert user.errors.of_kind?(:password, :blank)
      assert_equal digest, user.reload.password_digest
    end
  end

  test "keeps an account without a password valid when other attributes change" do
    Tenancy::Record.create_tenant("userorg") do
      user = Organizations::User.create!(first_name: "Ada", last_name: "Lovelace", email: "nopass3@example.com",
                                         skip_default_group: true)

      assert user.update(first_name: "Grace")
      assert user.update(password: nil)
    end
  end

  test "grid density defaults to standard and refuses a value outside the list" do
    user = Organizations::User.new
    assert_equal "standard", user.grid_density

    user.grid_density = "huge"
    assert_not user.valid?
    assert user.errors.of_kind?(:grid_density, :inclusion)
  end

  test "keyboard shortcuts default to on and take only yes or no" do
    user = Organizations::User.new
    assert user.keyboard_shortcuts

    [ "maybe", "", nil ].each do |value|
      user.keyboard_shortcuts = value
      assert_not user.valid?, value.inspect
      assert user.errors.of_kind?(:keyboard_shortcuts, :inclusion)
    end
    user.keyboard_shortcuts = "0"
    user.valid?
    assert_not user.errors.include?(:keyboard_shortcuts)
  end

  test "defaults appearance to system" do
    assert_equal "system", Organizations::User.new.appearance
  end

  test "rejects a sixteenth user on the test plan" do
    Tenancy::Record.create_tenant("userorg") do
      Organizations::Group.provision_identifier!("members", name: "Members")
      Organizations::User::PLAN_LIMIT.times do |index|
        Organizations::User.create!(
          first_name: "User",
          last_name: index.to_s,
          email: "user#{index}@example.com",
          password: "password"
        )
      end
      overflow = Organizations::User.new(
        first_name: "Over",
        last_name: "Flow",
        email: "overflow@example.com",
        password: "password"
      )

      assert_not overflow.save
      assert overflow.errors.of_kind?(:base, :plan_limit)
    end
  end

  test "the email code sign up creates the staged account, verified and in members, with or without its password" do
    provision_organization(platform_users(:one), "userorg")
    Tenancy::Record.with_tenant("userorg") do
      digest = BCrypt::Password.create("secret-pass", cost: BCrypt::Engine::MIN_COST)
      payload = { first_name: "Ada", last_name: "Lovelace", password_digest: digest }
      code = Organizations::EmailCode.issue(purpose: :sign_up, email: "ada@example.com", nonce: "n", payload:)

      assert_nil Organizations::User.sign_up_with_email_code(email: "ada@example.com", code: "000000", nonce: "x", password: true)
      user = Organizations::User.sign_up_with_email_code(email: "ada@example.com", code:, nonce: "n", password: true)

      assert user.persisted?
      assert user.email_verified?
      assert user.authenticate("secret-pass")
      assert_equal %w[ members ], user.groups.pluck(:identifier)
      assert_nil Organizations::User.sign_up_with_email_code(email: "ada@example.com", code:, nonce: "n", password: true)

      code = Organizations::EmailCode.issue(purpose: :sign_up, email: "bob@example.com", nonce: "n", payload: payload.merge(first_name: "Bob"))
      user = Organizations::User.sign_up_with_email_code(email: "bob@example.com", code:, nonce: "n", password: false)
      assert_not user.password_set?
      assert_equal "Bob", user.first_name
    end
  end

  test "the email code sign up creates no account past the plan limit or for an email that exists" do
    provision_organization(platform_users(:one), "userorg")
    Tenancy::Record.with_tenant("userorg") do
      payload = { first_name: "Ada", last_name: "Lovelace" }
      existing = platform_users(:one).email
      code = Organizations::EmailCode.issue(purpose: :sign_up, email: existing, nonce: "n", payload:)
      assert_no_difference -> { Organizations::User.count } do
        assert_not Organizations::User.sign_up_with_email_code(email: existing, code:, nonce: "n", password: true).persisted?
      end

      fill_plan
      code = Organizations::EmailCode.issue(purpose: :sign_up, email: "late@example.com", nonce: "n", payload:)
      user = Organizations::User.sign_up_with_email_code(email: "late@example.com", code:, nonce: "n", password: true)
      assert_not user.persisted?
      assert user.errors.of_kind?(:base, :plan_limit)
    end
  end

  test "the Google sign up creates a verified account without a password, in members and linked to the sub" do
    provision_organization(platform_users(:one), "userorg")
    Tenancy::Record.with_tenant("userorg") do
      user = Organizations::User.sign_up_with_google(sub: "sub-1", email: "Ada@Example.com", first_name: "Ada", last_name: "Lovelace")

      assert_equal [ "ada@example.com", "Ada", "Lovelace" ], [ user.email, user.first_name, user.last_name ]
      assert user.email_verified?
      assert_not user.password_set?
      assert_equal %w[ members ], user.groups.pluck(:identifier)
      assert_equal [ [ "google_oauth2", "sub-1" ] ], user.identities.pluck(:provider, :uid)
    end
  end

  test "the Google sign up never links nor creates for a linked sub, an existing email, a blank claim or a full plan" do
    provision_organization(platform_users(:one), "userorg")
    Tenancy::Record.with_tenant("userorg") do
      owner = Organizations::User.find_by!(email: platform_users(:one).email)
      owner.identities.create!(provider: "google_oauth2", uid: "sub-owner")
      counts = -> { [ Organizations::User.count, Organizations::Identity.count, Organizations::Membership.count ] }
      before = counts.call

      assert_nil Organizations::User.sign_up_with_google(sub: "sub-owner", email: "new@example.com", first_name: "N", last_name: "W")
      assert_nil Organizations::User.sign_up_with_google(sub: "sub-2", email: owner.email.upcase, first_name: "N", last_name: "W")
      assert_nil Organizations::User.sign_up_with_google(sub: "", email: "new@example.com", first_name: "N", last_name: "W")
      assert_nil Organizations::User.sign_up_with_google(sub: "sub-2", email: nil, first_name: "N", last_name: "W")
      fill_plan
      before = counts.call
      assert_nil Organizations::User.sign_up_with_google(sub: "sub-3", email: "late@example.com", first_name: "L", last_name: "T")
      assert_equal before, counts.call
      assert_equal [ "sub-owner" ], owner.identities.pluck(:uid)
    end
  end

  test "owners_locked_out? asks whether every owner keeps a method they can use" do
    provision_organization(platform_users(:one), "userorg")
    Tenancy::Record.with_tenant("userorg") do
      owner = Organizations::User.find_by!(email: platform_users(:one).email)

      assert_not Organizations::User.owners_locked_out?(password: true, email_code: false, google: false)
      assert_not Organizations::User.owners_locked_out?(password: false, email_code: true, google: false)
      assert Organizations::User.owners_locked_out?(password: false, email_code: false, google: true)

      owner.identities.create!(provider: "google_oauth2", uid: "sub-1")
      assert_not Organizations::User.owners_locked_out?(password: false, email_code: false, google: true)

      other = Organizations::User.create!(first_name: "No", last_name: "Pass", email: "nopass@example.com")
      other.memberships.create!(group: Organizations::Group.find_by!(identifier: "owners"))
      assert Organizations::User.owners_locked_out?(password: true, email_code: false, google: true)
      assert_not Organizations::User.owners_locked_out?(password: true, email_code: true, google: false)
    end
  end

  test "allows a sixteenth user on the standard plan" do
    Platform::Organization.create!(
      name: "Acme",
      slug: "userorg",
      created_by: platform_users(:one),
      plan: "standard",
      status: "success"
    )
    Tenancy::Record.create_tenant("userorg") do
      Organizations::Group.provision_identifier!("members", name: "Members")
      Organizations::User::PLAN_LIMIT.times do |index|
        Organizations::User.create!(
          first_name: "User",
          last_name: index.to_s,
          email: "user#{index}@example.com",
          password: "password"
        )
      end
      extra = Organizations::User.create!(
        first_name: "Over",
        last_name: "Flow",
        email: "overflow@example.com",
        password: "password"
      )

      assert extra.persisted?
    end
  end

  test "keeps the loaded permissions on the instance until reload" do
    Tenancy::Record.create_tenant("userorg") do
      role = Organizations::Role.create!(name: "Readers")
      role.permissions.create!(project: "*", resource: "projects", action: "read", scope: "all")
      group = Organizations::Group.create!(name: "Readers")
      group.group_roles.create!(role:)
      user = Organizations::User.create!(
        first_name: "Ada", last_name: "Lovelace", email: "ada@example.com", password: "password",
        skip_default_group: true
      )
      membership = user.memberships.create!(group:)
      assert user.allow?(:projects, :read)

      assert_no_queries do
        assert user.allow?(:projects, :read, project: "*", scope: :all)
        assert_not user.allow?(:projects, :update)
        assert_equal :all, user.permitted_project_identifiers(resource: "projects", action: :read)
        assert_equal [], user.permitted_project_identifiers
        assert_not user.permitted_project?("shop")
      end

      membership.destroy!
      assert user.allow?(:projects, :read), "the same instance keeps what it loaded"
      assert_not user.reload.allow?(:projects, :read)
    end
  end

  test "create, update and destroy become audit events without the secrets" do
    Tenancy::Record.create_tenant("userorg") do
      Organizations::Group.provision_identifier!("members", name: "Members")
      Organizations::AuditEvent.delete_all

      user = Organizations::User.create!(first_name: "Ada", last_name: "Lovelace", email: "ada@example.com", password: "password")
      created = Organizations::AuditEvent.find_by!(action: "user.created")
      assert_equal [ "Organizations::User", user.id, "Ada Lovelace (ada@example.com)" ], [ created.auditable_type, created.auditable_id, created.auditable_label ]
      assert_equal "[FILTERED]", created.diff["password_digest"]
      assert_equal [ nil, "ada@example.com" ], created.diff["email"]

      user = Organizations::User.find(user.id)
      user.update!(first_name: "Augusta")
      assert_equal({ "first_name" => [ "Ada", "Augusta" ] }, Organizations::AuditEvent.find_by!(action: "user.updated").diff)

      user.destroy!
      assert_equal "Augusta Lovelace (ada@example.com)", Organizations::AuditEvent.find_by!(action: "user.destroyed").auditable_label
      assert_no_match(/password"?\s*:\s*"password"/, Organizations::AuditEvent.all.map(&:diff).to_json)
    end
  end

  test "sole_owner_id names the only owner and nobody once there are two" do
    provision_organization(platform_users(:one), "userorg")
    Tenancy::Record.with_tenant("userorg") do
      owner = Organizations::User.order(:id).first
      assert_equal owner.id, Organizations::User.sole_owner_id
      assert owner.sole_owner?

      other = Organizations::User.create!(first_name: "Co", last_name: "Owner", email: "co-owner@example.com", password: "password")
      other.memberships.create!(group: Organizations::Group.find_by!(identifier: "owners"))
      assert_nil Organizations::User.sole_owner_id
      assert_not owner.reload.sole_owner?
    end
  end

  test "admit! puts a new person in a group the actor manages, with its event, and refuses one above them" do
    provision_organization(platform_users(:one), "userorg")
    Tenancy::Record.with_tenant("userorg") do
      owner = Organizations::User.order(:id).first
      design = Organizations::Group.create!(name: "Design")
      person = Organizations::User.create!(first_name: "Ada", last_name: "Lovelace", email: "ada-admit@example.com", password: "password", skip_default_group: true)
      Organizations::AuditEvent.delete_all

      assert design.admit!(person, actor: owner)
      assert_equal [ design.id ], person.groups.pluck(:id)
      assert_equal({ "added" => [ person.audit_label ] }, Organizations::AuditEvent.find_by!(action: "group.members_changed").diff)

      lead = Organizations::User.create!(first_name: "Lea", last_name: "D", email: "lead-admit@example.com", password: "password", skip_default_group: true)
      owners = Organizations::Group.find_by!(identifier: "owners")
      assert_not owners.admit!(person, actor: lead)
      assert_includes owners.errors.details[:base], { error: :escalation }
      assert_not person.groups.exists?(owners.id)
    end
  end

  test "never_signed_in leaves out who has a session or ever signed in" do
    provision_organization(platform_users(:one), "userorg")
    Tenancy::Record.with_tenant("userorg") do
      owner = Organizations::User.order(:id).first
      came = Organizations::User.create!(first_name: "Came", last_name: "In", email: "came@example.com", password: "password")
      never = Organizations::User.create!(first_name: "Never", last_name: "Came", email: "never@example.com", password: "password")
      owner.sessions.create!(authenticated_at: Time.current, last_seen_at: Time.current, ip_address: "127.0.0.1", user_agent: "test")
      Organizations::AuditEvent.create!(action: "session.signed_in", auditable_type: Organizations::User.name, auditable_id: came.id)

      assert_equal [ never ], Organizations::User.never_signed_in.to_a
    end
  end

  test "previous_visit_at and first_session? read only her earlier visits" do
    provision_organization(platform_users(:one), "userorg")
    Tenancy::Record.with_tenant("userorg") do
      user = Organizations::User.order(:id).first
      first = travel_to(5.days.ago) { user.sessions.create!(authenticated_at: Time.current, last_seen_at: Time.current, ip_address: "127.0.0.1", user_agent: "test") }
      assert user.first_session?(first)
      assert_nil user.previous_visit_at(first)

      first.update_columns(last_seen_at: 4.days.ago)
      current = user.sessions.create!(authenticated_at: Time.current, last_seen_at: Time.current, ip_address: "127.0.0.1", user_agent: "test")
      assert_not user.first_session?(current)
      assert_in_delta 4.days.ago, user.previous_visit_at(current), 1

      first.destroy
      travel_to(2.days.ago) { Organizations::AuditEvent.create!(action: "session.signed_out", auditable_type: Organizations::User.name, auditable_id: user.id) }
      assert_in_delta 2.days.ago, user.previous_visit_at(current), 1
    end
  end

  private
  def fill_plan
    (Organizations::User::PLAN_LIMIT - Organizations::User.count).times do |index|
      Organizations::User.create!(first_name: "Fill", last_name: index.to_s, email: "fill#{index}@example.com")
    end
  end
end
