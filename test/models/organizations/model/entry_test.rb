require "test_helper"
require "turbo/broadcastable/test_helper"

class Organizations::Model::EntryTest < ActiveSupport::TestCase
  include EntryTestHelper
  include ActiveJob::TestHelper
  include Turbo::Broadcastable::TestHelper

  self.use_transactional_tests = false

  teardown do
    destroy_tenant "modelorg", "otherorg", "fileorg"
    Platform::Organization.where(slug: %w[ modelorg otherorg fileorg ]).delete_all
    ActiveStorage::Attachment.delete_all
    ActiveStorage::Blob.delete_all
  end

  test "maps a published table and persists catalog values" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = publish_notes
      klass = Organizations::Model::Entry.for(model)
      row = klass.new(title: "Hello", status: "open", amount: 3)

      assert_equal "p#{model.project_id}_notes", klass.table_name
      assert_equal "Organizations::Model::Entry::ModelorgP#{model.project_id}Notes", klass.name
      assert_equal "record", klass.model_name.param_key
      assert_equal "Title", klass.human_attribute_name(:title)
      assert row.save
      assert_equal "Hello", klass.find(row.id).title

      model.model_attributes.create!(name: "Notes", identifier: "notes", kind: "text")
      publish(model.reload)
      klass = Organizations::Model::Entry.for(model)
      assert klass.find(row.id).update(notes: "Later")
    end
  end

  test "names a record by the display field, the first applied text, or the model and id" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Visit", identifier: "visits")
      model.model_attributes.create!(name: "Code", identifier: "code", kind: "integer")
      model.model_attributes.create!(name: "Place", identifier: "place", kind: "text")
      model.model_attributes.create!(name: "Note", identifier: "note", kind: "text")
      model.model_attributes.create!(name: "Status", identifier: "status", kind: "enumeration", enum_values: %w[ open closed ])
      model.model_attributes.create!(name: "On", identifier: "on", kind: "date")
      publish(model)
      model.model_attributes.create!(name: "Draft", identifier: "draft", kind: "text").update_column(:position, 0)
      attributes = model.model_attributes.index_by(&:identifier)
      klass = Organizations::Model::Entry.for(model)
      row = klass.create!(code: 1234, place: "Lisbon", note: "Later", status: "open", on: Date.new(2026, 10, 24))
      blank = klass.create!(code: 7, place: "  ")

      assert_equal "Lisbon", row.display_label
      assert_equal "Lisbon", Organizations::Model::Entry.fresh_for(model.reload).find(row.id).display_label
      assert_equal "Visit #{blank.id}", blank.display_label

      { "code" => "1,234", "status" => "open", "on" => I18n.l(Date.new(2026, 10, 24)), "note" => "Later" }.each do |identifier, label|
        model.reload.update!(display_attribute_id: attributes.fetch(identifier).id)
        assert_equal label, Organizations::Model::Entry.for(model).find(row.id).display_label, identifier
      end
      model.reload.update!(display_attribute_id: attributes.fetch("status").id)
      assert_equal "Visit #{blank.id}", Organizations::Model::Entry.for(model).find(blank.id).display_label
    end
  end

  test "falls back to the model name and id without an applied text field" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Counter", identifier: "counters")
      model.model_attributes.create!(name: "Total", identifier: "total", kind: "integer")
      publish(model)
      row = Organizations::Model::Entry.for(model).create!(total: 3)

      assert_equal "Counter #{row.id}", row.display_label
    end
  end

  test "validates required unique enumeration and integer fields" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = publish_notes
      klass = Organizations::Model::Entry.for(model)
      blank = klass.new
      assert_not blank.valid?
      assert blank.errors.of_kind?(:title, :blank)

      klass.create!(title: "One", status: "open")
      taken = klass.new(title: "One", status: "open")
      assert_not taken.valid?
      assert taken.errors.of_kind?(:title, :taken)

      bad_enum = klass.new(title: "Two", status: "nope")
      assert_not bad_enum.valid?
      assert bad_enum.errors.of_kind?(:status, :inclusion)

      bad_number = klass.new(title: "Two", status: "open", amount: "x")
      assert_not bad_number.valid?
      assert bad_number.errors.of_kind?(:amount, :not_a_number)
    end
  end

  test "visible_to recuts owned rows by own versus all" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = publish_notes(owned: true)
      klass = Organizations::Model::Entry.for(model)
      owner = Organizations::User.order(:id).first
      member = reader(model)
      klass.create!(title: "Mine", status: "open", owned_by_id: member.id)
      klass.create!(title: "Theirs", status: "open", owned_by_id: owner.id)

      assert_equal %w[ Mine Theirs ], klass.visible_to(owner, model, action: :read).order(:id).pluck(:title)
      assert_equal %w[ Mine ], klass.visible_to(member, model, action: :read).pluck(:title)
      stranger = Organizations::User.create!(
        first_name: "Out", last_name: "Side", email: "out@example.com", password: "password"
      )
      assert_equal 0, klass.visible_to(stranger, model, action: :read).count
    end
  end

  test "rows_across reads several tables in one query, cut to what the person may read" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      notes = publish_notes(owned: true)
      tags = publish_named("Tag", "tags")
      owner = Organizations::User.order(:id).first
      member = reader(notes)
      Organizations::Model::Entry.for(notes).create!(title: "Mine", status: "open", owned_by_id: member.id)
      Organizations::Model::Entry.for(notes).create!(title: "Theirs", status: "open", owned_by_id: owner.id)
      Organizations::Model::Entry.for(tags).create!
      models = Organizations::Model.where(id: [ notes.id, tags.id ]).includes(:project).order(:id)
      count = ->(model, scope) { scope.select(Arel.sql(model.id.to_s), Arel.star.count) }

      assert_equal [ [ notes.id, 2 ], [ tags.id, 1 ] ], Organizations::Model::Entry.rows_across(owner, models, &count).sort
      assert_equal [ [ notes.id, 1 ] ], Organizations::Model::Entry.rows_across(member, models, &count)

      stranger = Organizations::User.create!(first_name: "Out", last_name: "Side", email: "out@example.com", password: "password", skip_default_group: true)
      queries = 0
      counter = ->(*, payload) { queries += 1 unless payload[:name] == "SCHEMA" || payload[:cached] }
      ActiveSupport::Notifications.subscribed(counter, "sql.active_record") do
        assert_equal [], Organizations::Model::Entry.rows_across(stranger, models, &count)
      end
      assert_operator queries, :<=, 4
    end
  end

  test "includes a foreign key in the catalog and blocks destroy when referenced" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      customers = publish_named("Customer", "customers")
      orders = project.models.create!(name: "Order", identifier: "orders")
      orders.model_attributes.create!(
        name: "Customer", identifier: "customer", kind: "relation",
        cardinality: "n_to_one", related_model: customers, required: true
      )
      publish(orders)

      customer_class = Organizations::Model::Entry.for(customers.reload)
      order_class = Organizations::Model::Entry.for(orders)
      customer = customer_class.create!
      order = order_class.new(customer_id: customer.id)

      assert_includes order_class.relation_param_names, "customer_id"
      assert_equal customer_class, order_class.reflect_on_association(:customer).klass
      assert_equal customer_class.table_name, order.customer.class.table_name
      refute_equal order_class.table_name, order.customer.class.table_name
      assert order.save
      assert_equal customer.id, order_class.find(order.id).customer_id
      assert_equal customer.id, order_class.find(order.id).customer.id
      assert_not customer.destroy
      assert customer.errors.of_kind?(:base, :restrict_dependent)
      assert customer_class.exists?(customer.id)

      assert order.destroy
      assert customer.destroy
    end
  end

  test "discard sends the record to the trash, out of every default read, and restore brings it back" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      klass = Organizations::Model::Entry.for(publish_notes)
      note = klass.create!(title: "Hello", status: "open")
      other = klass.create!(title: "Other", status: "open")

      freeze_time do
        assert note.discard
        assert_equal Time.current, klass.discarded.find(note.id).discarded_at
      end
      assert_equal [ other.id ], klass.pluck(:id)
      assert_raises(ActiveRecord::RecordNotFound) { klass.find(note.id) }
      assert_equal 2, klass.with_discarded.count

      assert note.restore
      assert_nil klass.find(note.id).discarded_at
      assert_empty klass.discarded
    end
  end

  test "trash, restore and a final destroy each signal a refresh to the model's grid only" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      notes = publish_notes
      other = publish_named("Task", "tasks")
      note = Organizations::Model::Entry.for(notes).create!(title: "Hello")
      stream = Organizations::Model.stream_name(notes.id, :records)
      assert_equal "modelorg:records:#{notes.id}", stream

      assert_no_turbo_stream_broadcasts(stream) do
        perform_enqueued_jobs { Organizations::Model::Entry.for(other).create!.destroy }
      end
      assert_turbo_stream_broadcasts(stream, count: 1) { perform_enqueued_jobs { assert note.discard } }
      assert_turbo_stream_broadcasts(stream, count: 1) { perform_enqueued_jobs { assert note.restore } }
      assert_turbo_stream_broadcasts(stream, count: 1) { perform_enqueued_jobs { assert note.destroy } }
    end
  end

  test "a burst of writes to one model enqueues one debounced refresh" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      klass = Organizations::Model::Entry.for(publish_notes)
      # Publishing signals the builders too: only the burst's jobs count.
      clear_enqueued_jobs
      was = Turbo::ThreadDebouncer.debouncer_class
      Turbo::ThreadDebouncer.debouncer_class = Turbo::Debouncer
      begin
        assert_enqueued_jobs(1, only: Turbo::Streams::BroadcastStreamJob) do
          3.times { |index| klass.new.persist_payload({ "title" => "Note #{index}" }, actor: Organizations::User.first, create: true) }
          repeat_until(timeout: 5, pause: 0.05) { enqueued_jobs.any? { |job| job["job_class"] == "Turbo::Streams::BroadcastStreamJob" } }
        end
      ensure
        Turbo::ThreadDebouncer.debouncer_class = was
      end
    end
  end

  test "a value in the trash stays taken, so restoring never collides" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = publish_notes
      company = model.model_attributes.create!(name: "Company", identifier: "company", kind: "text")
      code = model.model_attributes.create!(name: "Code", identifier: "code", kind: "text")
      model.unique_keys.create!(attribute_ids: [ company.id, code.id ])
      publish(model)
      klass = Organizations::Model::Entry.for(model.reload)
      note = klass.create!(title: "Hello", company: "Acme", code: "A1")
      assert note.discard

      same_title = klass.new(title: "Hello")
      assert_not same_title.valid?
      assert same_title.errors.of_kind?(:title, :taken)
      same_key = klass.new(title: "Other", company: "Acme", code: "A1")
      assert_not same_key.valid?
      assert same_key.errors.of_kind?(:base, :taken)

      assert note.restore
      assert klass.exists?(note.id)
    end
  end

  test "a record a visible one points at stays out of the trash, one pointed at from the trash goes" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      customers = publish_named("Customer", "customers")
      orders = project.models.create!(name: "Order", identifier: "orders")
      orders.model_attributes.create!(
        name: "Customer", identifier: "customer", kind: "relation",
        cardinality: "n_to_one", related_model: customers, required: true
      )
      publish(orders)
      customer_class = Organizations::Model::Entry.for(customers.reload)
      order_class = Organizations::Model::Entry.for(orders)
      customer = customer_class.create!
      order = order_class.create!(customer_id: customer.id)

      assert_not customer.discard
      assert customer.errors.of_kind?(:base, :restrict_dependent)
      assert_nil customer_class.find(customer.id).discarded_at

      actor = Organizations::User.order(:id).first
      assert_equal [ order.id ], Organizations::Model::Entry.inverse_choices(orders, "customer_id", actor:, record: customer).map(&:id)
      assert order.discard
      assert_empty Organizations::Model::Entry.inverse_choices(orders, "customer_id", actor:, record: customer)
      assert customer.discard

      assert_not order.restore
      assert order.errors.of_kind?(:base, :dangling_relation)
      assert order_class.discarded.exists?(order.id)

      assert customer.restore
      assert order.restore
    end
  end

  test "a linked record stays out of the trash until the link is taken off, which deletes the junction row" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors, patients, junction, = publish_doctors_patients
      doctor_class = Organizations::Model::Entry.for(doctors)
      patient = Organizations::Model::Entry.for(patients).create!
      doctor = doctor_class.create!
      actor = Organizations::User.order(:id).first
      rule = doctor_class.link_rules.first
      assert doctor.add_links!(rule, [ patient.id ], actor:)

      assert_not patient.discard
      assert patient.errors.of_kind?(:base, :restrict_dependent)

      assert doctor.remove_links!(rule, [ patient.id ], actor:)
      assert_equal 0, Organizations::Model::Entry.for(junction).with_discarded.count
      assert patient.discard
    end
  end

  test "attaches a catalog file under the tenant prefix and rejects the rest" do
    seed_tenant
    signed_id = Tenancy::Record.create_tenant("fileorg") do
      ActiveStorage::Blob.create_and_upload!(
        io: StringIO.new(mini_png), filename: "other.png", content_type: "image/png"
      ).signed_id
    end

    Tenancy::Record.with_tenant("modelorg") do
      model = publish_photos(required: true)
      klass = Organizations::Model::Entry.for(model)
      assert_equal "file", klass.catalog_rule_for("photo")[:kind]
      assert_includes klass.file_param_names, "photo"

      blank = klass.new
      assert_not blank.valid?
      assert blank.errors.of_kind?(:photo, :blank)

      stolen = klass.new
      stolen.photo.attach(signed_id)
      assert_not stolen.valid?
      assert stolen.errors.of_kind?(:photo, :invalid)

      typed = klass.new
      typed.photo.attach(io: StringIO.new("hello"), filename: "note.txt", content_type: "text/plain")
      assert_not typed.valid?
      assert typed.errors.of_kind?(:photo, :content_type)

      heavy = klass.new
      blob = ActiveStorage::Blob.create_and_upload!(
        io: StringIO.new(mini_png), filename: "photo.png", content_type: "image/png"
      )
      blob.update_column(:byte_size, 6.megabytes)
      heavy.photo.attach(blob)
      assert_not heavy.valid?
      assert heavy.errors.of_kind?(:photo, :file_too_large)

      row = klass.new
      row.photo.attach(io: StringIO.new(mini_png), filename: "photo.png", content_type: "image/png")
      assert row.save
      assert row.photo.attached?
      assert_equal "image/png", row.photo.content_type
      assert row.photo.blob.key.start_with?("modelorg/")
    end
  end

  test "refuses unpublished models and isolates tenant class names" do
    seed_tenant
    seed_other

    Tenancy::Record.with_tenant("modelorg") do
      draft = project.models.create!(name: "Draft", identifier: "drafts")
      assert_raises(ArgumentError) { Organizations::Model::Entry.for(draft) }

      model = publish_notes
      klass = Organizations::Model::Entry.for(model)
      assert_includes klass.name, "Modelorg"
    end

    Tenancy::Record.with_tenant("otherorg") do
      model = publish_notes
      klass = Organizations::Model::Entry.for(model)
      assert_includes klass.name, "Otherorg"
    end
  end
end
