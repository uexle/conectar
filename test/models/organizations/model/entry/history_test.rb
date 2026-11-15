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

  test "a many-to-one target goes to both ends: set, moved and cleared; the key stays out of changed and fields join the links" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      customers, orders = publish_customers_orders
      orders.model_attributes.create!(name: "Note", identifier: "note", kind: "text")
      publish(orders)
      actor = Organizations::User.order(:id).first
      first, second = notes(customers).create!, notes(customers).create!
      order = notes(orders).new
      assert order.persist_payload({ "customer_id" => first.id.to_s }, actor:, create: true)
      assert order.persist_payload({ "customer_id" => second.id.to_s, "note" => "Call" }, actor:, create: false)
      assert order.persist_payload({ "customer_id" => "" }, actor:, create: false)
      assert order.persist_payload({ "customer_id" => "" }, actor:, create: false)

      origin = ->(change, customer) { link(orders, "customer", customers, customer, change) }
      ended = ->(change) { link(orders, "customer", orders, order, change) }
      assert_equal [
        [ "record.created", order.id, { "changed" => [], "links" => [ origin.("added", first) ] } ],
        [ "record.updated", first.id, { "changed" => [], "links" => [ ended.("added") ] } ],
        [ "record.updated", order.id, { "changed" => %w[ note ], "links" => [ origin.("removed", first), origin.("added", second) ] } ],
        [ "record.updated", first.id, { "changed" => [], "links" => [ ended.("removed") ] } ],
        [ "record.updated", second.id, { "changed" => [], "links" => [ ended.("added") ] } ],
        [ "record.updated", order.id, { "changed" => [], "links" => [ origin.("removed", second) ] } ],
        [ "record.updated", second.id, { "changed" => [], "links" => [ ended.("removed") ] } ]
      ], record_events.map { |event| [ event.action, event.auditable_id, event.diff ] }
    end
  end

  test "a many-to-many link without extras goes to both ends with the owner of the other end; one with no effect records nothing" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors, patients, = publish_doctors_patients(owned_patients: true)
      inverse = inverse_of(patients)
      actor = Organizations::User.order(:id).first
      member = reader(patients)
      doctor = notes(doctors).create!
      first, second = 2.times.map { notes(patients).create!(owned_by_id: actor.id) }
      hidden = notes(patients).create!(owned_by_id: actor.id)

      assert doctor.persist_payload({ "patients_add_ids" => [ first.id, second.id ] }, actor:, create: false)
      assert doctor.persist_payload({ "patients_add_ids" => [ first.id ], "patients_remove_ids" => [ hidden.id ] }, actor:, create: false)
      assert doctor.persist_payload({ "patients_add_ids" => [ hidden.id ] }, actor: member, create: false)
      assert doctor.persist_payload({ "patients_ids" => [ second.id ] }, actor:, create: false)

      forward = ->(change, patient) { link(doctors, "patients", patients, patient, change).merge("owner_id" => actor.id) }
      back = ->(change) { link(patients, inverse, doctors, doctor, change) }
      assert_equal [
        [ doctor.id, [ forward.("added", first), forward.("added", second) ] ],
        [ first.id, [ back.("added") ] ],
        [ second.id, [ back.("added") ] ],
        [ doctor.id, [ forward.("removed", first) ] ],
        [ first.id, [ back.("removed") ] ]
      ], record_events.map { |event| [ event.auditable_id, event.diff["links"] ] }
      assert(record_events.all? { |event| event.action == "record.updated" && event.diff["changed"] == [] })
      assert_equal [ nil, { "owned_by_id" => actor.id } ], record_events.map(&:metadata).uniq
    end
  end

  test "a junction row with extras goes to both ends: created, edited, trashed, restored and moved, with values only for marked extras" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors, patients, junction, = publish_doctors_patients
      junction.model_attributes.create!(name: "Since", identifier: "since", kind: "text", history_values: true)
      junction.model_attributes.create!(name: "Note", identifier: "note", kind: "text")
      publish(junction)
      inverse = inverse_of(patients)
      doctor_class = notes(doctors)
      this_col, other_col = doctor_class.junction_columns(doctor_class.link_rules.first)
      actor = Organizations::User.order(:id).first
      doctor = doctor_class.create!
      first, second = 2.times.map { notes(patients).create! }
      row = notes(junction).new

      assert row.persist_payload({ this_col => doctor.id, other_col => first.id, "since" => "2026" }, actor:, create: true)
      assert row.persist_payload({ "since" => "2027", "note" => "Private" }, actor:, create: false)
      assert row.persist_payload({ "note" => "Private" }, actor:, create: false)
      assert row.discard(actor:)
      assert row.restore(actor:)
      assert row.persist_payload({ other_col => second.id }, actor:, create: false)

      forward = ->(change, patient, details = {}) { link(doctors, "patients", patients, patient, change).merge(details) }
      back = ->(change, details = {}) { link(patients, inverse, doctors, doctor, change).merge(details) }
      created = { "changed" => %w[ since ], "values" => { "since" => [ nil, "2026" ] } }
      edited = { "changed" => %w[ since note ], "values" => { "since" => %w[ 2026 2027 ] } }
      assert_equal [
        [ doctor.id, [ forward.("added", first, created) ] ], [ first.id, [ back.("added", created) ] ],
        [ doctor.id, [ forward.("updated", first, edited) ] ], [ first.id, [ back.("updated", edited) ] ],
        [ doctor.id, [ forward.("discarded", first) ] ], [ first.id, [ back.("discarded") ] ],
        [ doctor.id, [ forward.("restored", first) ] ], [ first.id, [ back.("restored") ] ],
        [ doctor.id, [ forward.("removed", first), forward.("added", second) ] ], [ first.id, [ back.("removed") ] ], [ second.id, [ back.("added") ] ]
      ], record_events.map { |event| [ event.auditable_id, event.diff["links"] ] }
      assert_equal [ doctors.id, patients.id ], record_events.map(&:model_id).uniq.sort
      assert_not_includes record_events.to_json, "Private"

      assert row.discard(actor:)
      notes(junction).discarded.where(id: row.id).update_all(discarded_at: 31.days.ago)
      assert_no_difference -> { record_events.size } do
        Organizations::Model::Entry.purge_discarded
      end
    end
  end

  test "one operation, one event per record: a record created and linked twice gathers it all under one request" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors, patients, = publish_doctors_patients
      actor = Organizations::User.order(:id).first
      first, second = 2.times.map { notes(doctors).create! }
      Current.request_id = "req-batch"
      patient = notes(patients).new
      Organizations::Model::Entry::History.operation do
        assert patient.persist_payload({}, actor:, create: true)
        [ first, second ].each { |doctor| assert doctor.persist_payload({ "patients_add_ids" => [ patient.id ] }, actor:, create: false) }
      end

      events = record_events
      assert_equal [ [ "record.created", patient.id ], [ "record.updated", first.id ], [ "record.updated", second.id ] ], events.map { |event| [ event.action, event.auditable_id ] }
      assert_equal [ first.id, second.id ], events.first.diff["links"].map { |entry| entry["target_id"] }
      assert_equal %w[ req-batch ], events.map(&:request_id).uniq
    end
  end

  test "an end that no longer exists gets no event, and the entry stays on the other end" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors, patients, = publish_doctors_patients
      doctor = notes(doctors).create!
      Organizations::Model::Entry::History.operation do
        Organizations::Model::Entry::History.note_link("removed",
          { model_id: doctors.id, id: doctor.id, declared_in: doctors.id, attribute: "patients" },
          { model_id: patients.id, id: 999, declared_in: patients.id, attribute: inverse_of(patients) }, actor: nil)
      end

      assert_equal [ doctor.id ], record_events.map(&:auditable_id)
      assert_equal [ link(doctors, "patients", patients, 999, "removed") ], record_events.sole.diff["links"]
    end
  end

  test "a failing event on a link end rolls back the link and the junction row" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors, patients, junction, = publish_doctors_patients
      doctor_class = notes(doctors)
      this_col, other_col = doctor_class.junction_columns(doctor_class.link_rules.first)
      actor = Organizations::User.order(:id).first
      doctor = doctor_class.create!
      patient = notes(patients).create!

      failing_recorder(patients) do
        assert_raises(RuntimeError) { doctor.persist_payload({ "patients_add_ids" => [ patient.id ] }, actor:, create: false) }
        assert_raises(RuntimeError) { notes(junction).new.persist_payload({ this_col => doctor.id, other_col => patient.id }, actor:, create: true) }
      end

      assert_equal 0, notes(junction).count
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

  def link(model, attribute, target_model, target, change)
    { "model_id" => model.id, "attribute" => attribute, "target_model_id" => target_model.id, "target_id" => target.is_a?(Integer) ? target : target.id, "change" => change }
  end

  def inverse_of(model) = model.model_attributes.find_by!(cardinality: "n_to_n").identifier

  def assert_no_personal_data(event, actor)
    stored = event.attributes.slice("actor_label", "auditable_label", "metadata", "diff").to_json
    [ actor.first_name, actor.last_name, actor.email ].each { |personal| assert_not_includes stored, personal }
  end

  # Sem modelo, falha todo evento; com modelo, só os dos registros dele.
  def failing_recorder(model = nil)
    original = Audit::Recorder.method(:record)
    Audit::Recorder.define_singleton_method(:record) do |**args|
      raise "audit down" if model.nil? || args[:auditable].class.schema_model_id == model.id

      original.call(**args)
    end
    yield
  ensure
    Audit::Recorder.define_singleton_method(:record, original)
  end
end
