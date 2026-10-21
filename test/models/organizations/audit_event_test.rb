require "test_helper"

class Organizations::AuditEventTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    provision_organization(platform_users(:two), "beta")
  end

  teardown do
    Current.reset
    destroy_tenant "beta", "acme"
    Platform::Organization.delete_all
  end

  test "takes the category from the action and only accepts the actions of the tenant catalog" do
    Tenancy::Record.with_tenant("acme") do
      assert_equal "model", Organizations::AuditEvent.create!(action: "model.published").category
      assert_raises(ActiveRecord::RecordInvalid) { Organizations::AuditEvent.create!(action: "organization.created") }
      assert_raises(ActiveRecord::RecordInvalid) { Organizations::AuditEvent.create!(action: "user.created", outcome: "maybe") }
    end
  end

  test "is append only" do
    Tenancy::Record.with_tenant("acme") do
      event = Organizations::AuditEvent.create!(action: "user.created")

      assert_raises(ActiveRecord::ReadOnlyRecord) { event.update!(outcome: "failure") }
      assert_raises(ActiveRecord::ReadOnlyRecord) { event.destroy }
      assert_raises(ActiveRecord::ReadOnlyRecord) { event.delete }
      assert Organizations::AuditEvent.exists?(event.id)
    end
  end

  test "records into the current tenant and refuses to run without one" do
    Tenancy::Record.with_tenant("acme") do
      Audit::Recorder.record(trail: Organizations::AuditEvent, action: "role.updated", metadata: { "note" => "acme" })
    end

    Tenancy::Record.without_tenant do
      assert_raises(ActiveRecord::Tenanted::NoTenantError) do
        Audit::Recorder.record(trail: Organizations::AuditEvent, action: "role.updated")
      end
    end
    assert_empty Platform::AuditEvent.where(action: "role.updated")
  end

  test "an event of one tenant is never visible in another" do
    Tenancy::Record.with_tenant("acme") { Organizations::AuditEvent.delete_all; Audit::Recorder.record(trail: Organizations::AuditEvent, action: "role.updated", metadata: { "note" => "acme only" }) }

    Tenancy::Record.with_tenant("beta") do
      assert_empty Organizations::AuditEvent.where(action: "role.updated")
    end
    Tenancy::Record.with_tenant("acme") do
      assert_equal [ "acme only" ], Organizations::AuditEvent.where(action: "role.updated").map { |event| event.metadata["note"] }
    end
  end

  test "the actor is the signed in tenant user, never a portal user" do
    Tenancy::Record.with_tenant("acme") do
      owner = Organizations::User.find_by!(email: platform_users(:one).email)
      Current.session = owner.sessions.create!

      event = Audit::Recorder.record(trail: Organizations::AuditEvent, action: "role.updated")

      assert_equal [ "Organizations::User", owner.id, owner.audit_label ], [ event.actor_type, event.actor_id, event.actor_label ]
    end
  end

  test "purge_expired removes only events past the retention" do
    Tenancy::Record.with_tenant("acme") do
      Organizations::AuditEvent.delete_all
      old = Organizations::AuditEvent.create!(action: "user.created", created_at: (Audit::Trail::RETENTION + 1.day).ago)
      fresh = Organizations::AuditEvent.create!(action: "user.updated", created_at: (Audit::Trail::RETENTION - 1.day).ago)

      Organizations::AuditEvent.purge_expired

      assert_not Organizations::AuditEvent.exists?(old.id)
      assert Organizations::AuditEvent.exists?(fresh.id)
    end
  end

  test "lists newest first with a category filter from its own catalog" do
    catalog = Organizations::AuditEvent.listing_catalog

    assert_equal "created_at", catalog.default_sort
    assert_equal "desc", catalog.default_dir
    assert_equal %w[ user group role project setting model session password email token request ], catalog.filter_values
  end
end
