require "test_helper"

class Organizations::Model::Entry::HistoryTest < ActiveSupport::TestCase
  include EntryTestHelper

  self.use_transactional_tests = false

  setup { Current.source = "web" }

  teardown do
    Current.reset
    destroy_tenant "modelorg"
    Platform::Organization.where(slug: "modelorg").delete_all
    ActiveStorage::Attachment.delete_all
    ActiveStorage::Blob.delete_all
  end

  test "a create records the filled fields in catalog order, with ids, a technical label and the actor by id only" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = publish_notes
      actor = Organizations::User.order(:id).first
      Current.request_id = "req-1"
      note = notes(model).new
      assert note.persist_payload({ "amount" => "3", "title" => "Hello", "status" => "" }, actor:, create: true)

      event = record_events.sole
      assert_equal "record.created", event.action
      assert_equal [ model.project_id, model.id, note.id, "notes #{note.id}" ], [ event.project_id, event.model_id, event.auditable_id, event.auditable_label ]
      assert_equal [ "Organizations::User", actor.id, nil, "web", "req-1" ], [ event.actor_type, event.actor_id, event.actor_label, event.source, event.request_id ]
      assert_equal({ "changed" => %w[ title amount ] }, event.diff)
      assert_nil event.metadata
      assert_no_personal_data event, actor
    end
  end

  test "an update keeps values only for the fields marked, before and after; the others only say they changed" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = publish_notes
      mark(model, "status")
      actor = Organizations::User.order(:id).first
      note = notes(model).create!(title: "Hello", status: "open", amount: 1)

      assert note.persist_payload({ "title" => "Private text", "status" => "closed", "amount" => "1" }, actor:, create: false)

      event = record_events.sole
      assert_equal "record.updated", event.action
      assert_equal({ "changed" => %w[ title status ], "values" => { "status" => %w[ open closed ] } }, event.diff)
      assert_not_includes event.attributes.values.to_json, "Private text"
      assert_no_personal_data event, actor
    end
  end

  test "a create keeps nil as the value before of a field marked" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = publish_notes
      mark(model, "amount")
      assert notes(model).new.persist_payload({ "title" => "Hello", "amount" => "4" }, actor: nil, create: true)

      event = record_events.sole
      assert_equal({ "changed" => %w[ title amount ], "values" => { "amount" => [ nil, 4 ] } }, event.diff)
      assert_equal [ nil, nil, "system" ], [ event.actor_type, event.actor_id, event.actor_label ]
    end
  end

  test "an update that changes no value, or only blanks an empty field, records nothing" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = publish_notes
      note = notes(model).create!(title: "Hello", amount: 2)
      actor = Organizations::User.order(:id).first

      assert note.persist_payload({ "title" => "Hello", "status" => "", "amount" => "2" }, actor:, create: false)
      assert_empty record_events
    end
  end

  test "the option takes effect at once and turning it off keeps the earlier events" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = publish_notes
      actor = Organizations::User.order(:id).first
      id = notes(model).create!(title: "Hello", amount: 1).id

      mark(model, "amount")
      assert notes(model).find(id).persist_payload({ "amount" => "2" }, actor:, create: false)
      mark(model, "amount", false)
      assert notes(model).find(id).persist_payload({ "amount" => "3" }, actor:, create: false)

      assert_equal [ { "changed" => %w[ amount ], "values" => { "amount" => [ 1, 2 ] } }, { "changed" => %w[ amount ] } ], record_events.map(&:diff)
    end
  end

  test "a marked field whose name looks like a secret is filtered" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Key", identifier: "keys")
      model.model_attributes.create!(name: "Api token", identifier: "api_token", kind: "text", history_values: true)
      publish(model)

      assert notes(model).new.persist_payload({ "api_token" => "sk-live" }, actor: nil, create: true)
      assert_equal({ "changed" => %w[ api_token ], "values" => { "api_token" => "[FILTERED]" } }, record_events.sole.diff)
    end
  end

  test "a new attachment names the field, never the file" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = publish_photos
      actor = Organizations::User.order(:id).first
      asset = notes(model).create!

      upload = { io: StringIO.new(mini_png), filename: "private-scan.png", content_type: "image/png" }
      assert asset.persist_payload({ "photo" => upload }, actor:, create: false)

      event = record_events.sole
      assert_equal({ "changed" => %w[ photo ] }, event.diff)
      assert_not_includes event.attributes.to_json, "private-scan"
      assert_not_includes event.attributes.to_json, asset.reload.photo.blob.key
    end
  end

  test "trash and restore record the state with the actor; a refused one records nothing" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      customers, orders = publish_customers_orders
      actor = Organizations::User.order(:id).first
      customer = notes(customers).create!
      order = notes(orders).create!(customer_id: customer.id)

      assert_not customer.discard(actor:)
      assert order.discard(actor:)
      assert customer.discard(actor:)
      assert_not order.restore(actor:)
      assert customer.restore(actor:)

      events = record_events
      assert_equal [ [ "record.discarded", order.id ], [ "record.discarded", customer.id ], [ "record.restored", customer.id ] ], events.map { |event| [ event.action, event.auditable_id ] }
      assert_equal [ %w[ active discarded ], %w[ active discarded ], %w[ discarded active ] ], events.map { |event| event.diff["state"] }
      assert(events.all? { |event| event.actor_id == actor.id })
    end
  end

  test "a failing event rolls back the create, the update, the trash and the restore" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = publish_notes
      klass = notes(model)
      actor = Organizations::User.order(:id).first
      note = klass.create!(title: "Hello")
      gone = klass.create!(title: "Gone").tap { |record| record.discard(actor:) }
      Organizations::AuditEvent.where(category: "record").delete_all

      failing_recorder do
        assert_raises(RuntimeError) { klass.new.persist_payload({ "title" => "New" }, actor:, create: true) }
        assert_raises(RuntimeError) { klass.find(note.id).persist_payload({ "title" => "Later" }, actor:, create: false) }
        assert_raises(RuntimeError) { klass.find(note.id).discard(actor:) }
        assert_raises(RuntimeError) { klass.discarded.find(gone.id).restore(actor:) }
      end

      assert_equal [ "Hello" ], klass.pluck(:title)
      assert klass.discarded.exists?(gone.id)
      assert_empty record_events
    end
  end

  test "an owned model keeps the owner after the write; a model without owner has no such key" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      owned = publish_notes(owned: true)
      plain = publish_named("Task", "tasks")
      actor = Organizations::User.order(:id).first

      assert notes(owned).new.persist_payload({ "title" => "Mine" }, actor:, create: true)
      record = notes(plain).new
      assert record.persist_payload({}, actor:, create: true)
      assert record.discard(actor:)

      owned_event, *plain_events = record_events
      assert_equal({ "owned_by_id" => actor.id }, owned_event.metadata)
      assert(plain_events.all? { |event| event.metadata.nil? })
      assert_equal({ "changed" => [] }, plain_events.first.diff)
    end
  end

  test "a change of links alone records nothing, and a foreign key never counts as a field" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      customers, orders = publish_customers_orders
      orders.model_attributes.create!(name: "Note", identifier: "note", kind: "text")
      publish(orders)
      doctors, patients, = publish_doctors_patients
      actor = Organizations::User.order(:id).first
      first, second = notes(customers).create!, notes(customers).create!
      order = notes(orders).create!(customer_id: first.id)
      patient = notes(patients).create!
      doctor = notes(doctors).create!

      assert order.persist_payload({ "customer_id" => second.id.to_s }, actor:, create: false)
      assert doctor.persist_payload({ "patients_ids" => [ patient.id.to_s ] }, actor:, create: false)
      assert_empty record_events

      assert order.persist_payload({ "customer_id" => first.id.to_s, "note" => "Call" }, actor:, create: false)
      assert_equal({ "changed" => %w[ note ] }, record_events.sole.diff)
    end
  end

  test "a junction record has no history of its own" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors, patients, junction, = publish_doctors_patients
      junction.model_attributes.create!(name: "Since", identifier: "since", kind: "text")
      publish(junction)
      doctor_class = notes(doctors)
      this_col, other_col = doctor_class.junction_columns(doctor_class.link_rules.first)
      actor = Organizations::User.order(:id).first
      row = notes(junction).new
      assert row.persist_payload({ this_col => doctor_class.create!.id, other_col => notes(patients).create!.id, "since" => "2026" }, actor:, create: true)
      assert row.persist_payload({ "since" => "2027" }, actor:, create: false)
      assert row.discard

      assert_empty record_events
    end
  end

  test "the trash purge and the audit retention" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      klass = notes(publish_notes)
      note = klass.create!(title: "Old")
      assert note.discard
      klass.discarded.where(id: note.id).update_all(discarded_at: 31.days.ago)
      assert_no_difference -> { record_events.size } do
        Organizations::Model::Entry.purge_discarded
      end
      assert_not klass.with_discarded.exists?(note.id)

      record_events.sole.then { |event| Organizations::AuditEvent.where(id: event.id).update_all(created_at: (Audit::Trail::RETENTION + 1.day).ago) }
      Organizations::AuditEvent.purge_expired
      assert_empty record_events
    end
  end

  private
  def notes(model) = Organizations::Model::Entry.for(model.reload)

  def record_events = Organizations::AuditEvent.where(category: "record").order(:id).to_a

  def mark(model, identifier, on = true)
    model.model_attributes.find_by!(identifier:).update!(history_values: on)
  end

  def publish_customers_orders
    customers = publish_named("Customer", "customers")
    orders = project.models.create!(name: "Order", identifier: "orders")
    orders.model_attributes.create!(name: "Customer", identifier: "customer", kind: "relation", cardinality: "n_to_one", related_model: customers)
    publish(orders)
    [ customers.reload, orders ]
  end

  def assert_no_personal_data(event, actor)
    stored = event.attributes.slice("actor_label", "auditable_label", "metadata", "diff").to_json
    [ actor.first_name, actor.last_name, actor.email ].each { |personal| assert_not_includes stored, personal }
  end

  def failing_recorder
    original = Audit::Recorder.method(:record)
    Audit::Recorder.define_singleton_method(:record) { |**| raise "audit down" }
    yield
  ensure
    Audit::Recorder.define_singleton_method(:record, original)
  end
end
