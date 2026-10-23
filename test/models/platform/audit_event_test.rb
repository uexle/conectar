require "test_helper"

class Platform::AuditEventTest < ActiveSupport::TestCase
  test "takes the category from the action" do
    event = Platform::AuditEvent.create!(action: "group.members_changed")

    assert_equal "group", event.category
  end

  test "validates outcome and source" do
    assert_not Platform::AuditEvent.new(action: "user.created", outcome: "maybe").valid?
    assert_not Platform::AuditEvent.new(action: "user.created", source: "carrier pigeon").valid?
    assert Platform::AuditEvent.new(action: "user.created", source: "api").valid?
  end

  test "is append only" do
    event = Platform::AuditEvent.create!(action: "user.created")

    assert_raises(ActiveRecord::ReadOnlyRecord) { event.update!(outcome: "failure") }
    assert_raises(ActiveRecord::ReadOnlyRecord) { event.destroy }
    assert_raises(ActiveRecord::ReadOnlyRecord) { event.delete }
    assert_raises(ActiveRecord::ReadOnlyRecord) { event.destroy! }
    assert Platform::AuditEvent.exists?(event.id)
    assert_raises(ActiveRecord::ReadOnlyRecord) { event.update_column(:outcome, "failure") }
  end

  test "keeps the labels of an actor that no longer exists" do
    ana = Platform::User.create!(first_name: "Ana", last_name: "Silva", email: "ana@example.com", password: "password", password_confirmation: "password")
    Current.session = ana.sessions.create!
    event = Audit::Recorder.record(trail: Platform::AuditEvent, action: "role.updated", auditable: platform_roles(:staff))
    Current.reset

    ana.reload.destroy!

    assert_equal "Ana Silva (ana@example.com)", event.reload.actor_label
  end

  test "purge_expired removes only events past the retention, in batches" do
    old = Platform::AuditEvent.create!(action: "user.created", created_at: (Audit::Trail::RETENTION + 1.day).ago)
    edge = Platform::AuditEvent.create!(action: "user.updated", created_at: (Audit::Trail::RETENTION - 1.day).ago)
    fresh = Platform::AuditEvent.create!(action: "user.destroyed")

    Platform::AuditEvent.purge_expired(batch_size: 1)

    assert_not Platform::AuditEvent.exists?(old.id)
    assert Platform::AuditEvent.exists?(edge.id)
    assert Platform::AuditEvent.exists?(fresh.id)
  end

  test "lists newest first with a category filter" do
    assert_equal "created_at", Platform::AuditEvent.listing_catalog.default_sort
    assert_equal "desc", Platform::AuditEvent.listing_catalog.default_dir
    assert_equal :category, Platform::AuditEvent.listing_catalog.filter_attribute.to_sym
    assert_includes Platform::AuditEvent.listing_catalog.filter_values, "organization"
  end
end
