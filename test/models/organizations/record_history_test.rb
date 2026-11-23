require "test_helper"

class Organizations::RecordHistoryTest < ActiveSupport::TestCase
  include EntryTestHelper

  self.use_transactional_tests = false

  setup { Current.source = "web" }

  teardown do
    Current.reset
    destroy_tenant "modelorg", "otherorg"
    Platform::Organization.where(slug: %w[ modelorg otherorg ]).delete_all
  end

  test "a record's events: by model and id, never by type, newest first, on the record index" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      notes = publish_notes
      tasks = publish_named("Task", "tasks")
      note = create(notes, { "title" => "One" })
      other = create(notes, { "title" => "Two" })
      task = create(tasks)
      assert_equal note.id, task.id
      update(note, { "amount" => "2" })
      travel_to(1.minute.ago) { update(note, { "amount" => "3" }) }
      Organizations::AuditEvent.where(model_id: notes.id).update_all(auditable_type: "Old::Class")

      reader = user(audit: true, read: { notes => "all", tasks => "all" })
      relation = Organizations::RecordHistory.new(reader).for_record(notes, note.id)

      events = relation.to_a
      assert_equal 3, events.size
      assert(events.all? { |event| event.model_id == notes.id && event.auditable_id == note.id && event.category == "record" })
      assert_equal events.sort_by { |event| [ -event.created_at.to_f, -event.id ] }, events
      assert_not_includes events.map(&:auditable_id), other.id
      assert_includes relation.explain.inspect, "index_organizations_audit_events_on_record"
    end
  end

  test "without audit:read nothing, even with manage on the model" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      notes = publish_notes
      note = create(notes, { "title" => "One" })
      reader = user(read: { notes => "all" }, action: "manage")

      assert_empty Organizations::RecordHistory.new(reader).events
      assert_empty Organizations::RecordHistory.new(reader).for_record(notes, note.id)
    end
  end

  test "audit:read without read on a model, or read only in another project, hides that model and keeps the others" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      notes = publish_notes
      tasks = publish_named("Task", "tasks")
      note = create(notes, { "title" => "One" })
      task = create(tasks)
      elsewhere = Organizations::Project.create!(name: "Elsewhere")
      far_notes = publish(elsewhere.models.create!(name: "Note", identifier: "notes"))
      far_note = create(far_notes)

      reader = user(audit: true, read: { tasks => "all", far_notes => "all" })
      history = Organizations::RecordHistory.new(reader)

      assert_equal [ [ tasks.id, task.id ], [ far_notes.id, far_note.id ] ], history.events.order(:id).map { |event| [ event.model_id, event.auditable_id ] }
      assert_empty history.for_record(notes, note.id)
    end
  end

  test "all sees active, trashed and purged records" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      notes = publish_notes
      active = create(notes, { "title" => "Active" })
      trashed = create(notes, { "title" => "Trashed" })
      purged = create(notes, { "title" => "Purged" })
      assert trashed.discard(actor: admin)
      assert purged.discard(actor: admin)
      entry(notes).discarded.where(id: purged.id).update_all(discarded_at: 31.days.ago)
      Organizations::Model::Entry.purge_discarded
      assert_not entry(notes).with_discarded.exists?(purged.id)

      history = Organizations::RecordHistory.new(user(audit: true, read: { notes => "all" }))

      assert_equal %w[ record.created ], history.for_record(notes, active.id).map(&:action)
      assert_equal %w[ record.discarded record.created ], history.for_record(notes, trashed.id).map(&:action)
      assert_equal %w[ record.discarded record.created ], history.for_record(notes, purged.id).map(&:action)
      assert_equal 5, history.events.count
    end
  end

  test "a destroyed model, an unpublished model or an event from another project disappears, even with all" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      notes = publish_notes
      tasks = publish_named("Task", "tasks")
      second = Organizations::Project.create!(name: "Second")
      gone = second.models.create!(name: "Gone", identifier: "gones")
      publish(gone)
      create(notes, { "title" => "One" })
      create(tasks)
      create(gone)
      moved = create(notes, { "title" => "Moved" })

      reader = user(audit: true, extra: [ [ "*", "*", "all" ] ])
      assert_equal 4, Organizations::RecordHistory.new(reader).events.count

      Organizations::AuditEvent.where(model_id: notes.id, auditable_id: moved.id).update_all(project_id: second.id)

      tasks.update_columns(published_at: nil)
      assert second.destroy
      assert_not Organizations::Model.exists?(gone.id)

      events = Organizations::RecordHistory.new(reader.reload).events
      assert_equal [ [ notes.id, "record.created" ] ], events.map { |event| [ event.model_id, event.action ] }
      assert_empty Organizations::RecordHistory.new(reader).for_record(notes, moved.id)
    end
  end

  test "a model without owner and a reader with own only: nothing for that model" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      notes = publish_notes
      reader = user(audit: true, read: { notes => "own" })
      note = create(notes, { "title" => "One" }, actor: reader)

      assert_empty Organizations::RecordHistory.new(reader).events
      assert_empty Organizations::RecordHistory.new(reader).for_record(notes, note.id)
    end
  end

  test "an owned model and a reader with own only: the own active records with the reader as owner in the event" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      notes = publish_notes(owned: true)
      reader = user(audit: true, read: { notes => "own" })
      mine = create(notes, { "title" => "Mine" }, actor: reader)
      update(mine, { "amount" => "1" }, actor: reader)
      theirs = create(notes, { "title" => "Theirs" }, actor: admin)
      trashed = create(notes, { "title" => "Trashed" }, actor: reader)
      assert trashed.discard(actor: reader)
      purged = create(notes, { "title" => "Purged" }, actor: reader)
      assert purged.discard(actor: reader)
      entry(notes).discarded.where(id: purged.id).update_all(discarded_at: 31.days.ago)
      Organizations::Model::Entry.purge_discarded
      ownerless = create(notes, { "title" => "Ownerless" }, actor: reader)
      Organizations::AuditEvent.where(model_id: notes.id, auditable_id: ownerless.id).update_all(metadata: nil)

      history = Organizations::RecordHistory.new(reader)

      assert_equal [ [ mine.id, "record.updated" ], [ mine.id, "record.created" ] ], history.events.order(id: :desc).map { |event| [ event.auditable_id, event.action ] }
      [ theirs, trashed, purged, ownerless ].each { |record| assert_empty history.for_record(notes, record.id) }
      assert_includes history.for_record(notes, mine.id).explain.inspect, "index_organizations_audit_events_on_record"
    end
  end

  test "a transfer: the new owner sees only the events with them as owner, the former owner loses all, all sees all" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      notes = publish_notes(owned: true)
      first = user(audit: true, read: { notes => "own" }, email: "first@example.com")
      second = user(audit: true, read: { notes => "own" }, email: "second@example.com")
      everyone = user(audit: true, read: { notes => "all" }, email: "all@example.com")
      note = create(notes, { "title" => "Shared" }, actor: first)
      update(note, { "amount" => "1" }, actor: first)
      entry(notes).where(id: note.id).update_all(owned_by_id: second.id)
      update(entry(notes).find(note.id), { "amount" => "2" }, actor: second)

      visible = Organizations::RecordHistory.new(second).for_record(notes, note.id).to_a
      assert_equal %w[ record.updated ], visible.map(&:action)
      assert_equal({ "owned_by_id" => second.id }, Organizations::AuditEvent.find(visible.sole.id).metadata)
      assert_empty Organizations::RecordHistory.new(first).for_record(notes, note.id)
      assert_empty Organizations::RecordHistory.new(first).events
      assert_equal 3, Organizations::RecordHistory.new(everyone).for_record(notes, note.id).count
    end
  end

  test "a reader without all gets no owner id, in the metadata or the diff; a reader with all gets both" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      notes = publish_notes(owned: true)
      mark(notes, "amount")
      owner = user(audit: true, read: { notes => "own" }, email: "own@example.com")
      everyone = user(audit: true, read: { notes => "all" }, email: "all@example.com")
      note = create(notes, { "title" => "One", "amount" => "1" }, actor: owner)
      event = Organizations::AuditEvent.where(model_id: notes.id, auditable_id: note.id).sole
      planted = { "changed" => %w[ title owned_by amount ], "values" => { "amount" => [ nil, 1 ], "owned_by" => [ nil, owner.id ] } }
      Organizations::AuditEvent.where(id: event.id).update_all([ "diff = ?", planted.to_json ])

      own_event = Organizations::RecordHistory.new(owner).for_record(notes, note.id).sole
      assert_equal({}, own_event.metadata)
      assert_equal({ "changed" => %w[ title amount ], "values" => { "amount" => [ nil, 1 ] } }, own_event.diff)
      assert_equal event.id, Organizations::RecordHistory.new(owner).events.sole.id
      assert_not_includes Organizations::RecordHistory.new(owner).events.sole.attributes.to_json, "owned_by"

      all_event = Organizations::RecordHistory.new(everyone).for_record(notes, note.id).sole
      assert_equal({ "owned_by_id" => owner.id }, all_event.metadata)
      assert_equal planted, all_event.diff
    end
  end

  test "an own reader loses an event whose project no longer matches the model's, and gets read-only records" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      notes = publish_notes(owned: true)
      second = Organizations::Project.create!(name: "Second")
      reader = user(audit: true, read: { notes => "own" })
      kept = create(notes, { "title" => "Kept" }, actor: reader)
      moved = create(notes, { "title" => "Moved" }, actor: reader)
      Organizations::AuditEvent.where(model_id: notes.id, auditable_id: moved.id).update_all(project_id: second.id)

      history = Organizations::RecordHistory.new(reader)

      assert_equal [ kept.id ], history.events.map(&:auditable_id)
      assert_empty history.for_record(notes, moved.id)

      event = history.for_record(notes, kept.id).first
      assert_raises(ActiveRecord::ReadOnlyRecord) { event.update!(auditable_label: "x") }
      assert_raises(ActiveRecord::ReadOnlyRecord) { event.save }
    end
  end

  test "the filter comes before count, pagination and search" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      notes = publish_notes(owned: true)
      tasks = publish_named("Task", "tasks")
      reader = user(audit: true, read: { notes => "own" })
      mine = 3.times.map { |index| create(notes, { "title" => "Mine #{index}" }, actor: reader) }
      2.times { |index| create(notes, { "title" => "Theirs #{index}" }, actor: admin) }
      2.times { create(tasks) }
      update(mine.first, { "amount" => "5" }, actor: reader)

      relation = Organizations::RecordHistory.new(reader).events
      assert_equal 4, relation.count

      page = Formable::Page.new(relation, page: 2, per: 3)
      assert_equal [ 4, 2, 2 ], [ page.total, page.pages, page.page ]
      assert_equal 1, page.records.to_a.size
      assert(page.records.all? { |event| event.model_id == notes.id && mine.map(&:id).include?(event.auditable_id) })

      search = Activity::Query.new(relation, kind: :audit, query: { "q" => "created", "category" => [ "record" ] }).records
      assert_equal 3, search.count
      assert_equal mine.map(&:id).sort, search.map(&:auditable_id).sort
      assert_equal 3, Formable::Page.new(search, per: 2).total
    end
  end

  test "another tenant's events with the same model and record ids never appear" do
    seed_tenant
    seed_other

    ids = Tenancy::Record.with_tenant("otherorg") do
      notes = publish_notes
      note = create(notes, { "title" => "Elsewhere" })
      update(note, { "amount" => "9" })
      [ notes.id, note.id ]
    end

    Tenancy::Record.with_tenant("modelorg") do
      notes = publish_notes
      note = create(notes, { "title" => "Here" })
      assert_equal ids, [ notes.id, note.id ]

      history = Organizations::RecordHistory.new(user(audit: true, read: { notes => "all" }))
      assert_equal %w[ record.created ], history.for_record(notes, note.id).map(&:action)
      assert_equal 1, history.events.count
    end
  end

  test "a link shows only when the reader can read the other end, and the owner id only with all" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors, patients, = publish_doctors_patients(owned_patients: true)
      member = user(audit: true, read: { doctors => "all", patients => "own" })
      doctor = create(doctors)
      mine, theirs, trashed, transferred = 4.times.map { entry(patients).create!(owned_by_id: member.id) }
      theirs.update_columns(owned_by_id: admin.id)
      update(doctor, { "patients_add_ids" => [ mine, theirs, trashed, transferred ].map(&:id) })
      transferred.update_columns(owned_by_id: admin.id)
      trashed.update_columns(discarded_at: Time.current)

      shown = ->(reader) { Organizations::RecordHistory.new(reader).for_record(doctors, doctor.id).first.diff }
      every = user(audit: true, read: { doctors => "all", patients => "all" }, email: "every@example.com")
      assert_equal [ mine, theirs, trashed, transferred ].zip([ member, admin, member, member ]).map { |patient, owner| [ patient.id, owner.id ] },
        shown.(every)["links"].map { |link| link.values_at("target_id", "owner_id") }
      assert_not shown.(every).key?("links_hidden")

      assert_equal [ { "model_id" => doctors.id, "attribute" => "patients", "target_model_id" => patients.id, "target_id" => mine.id, "change" => "added" } ], shown.(member)["links"]
      assert shown.(member)["links_hidden"]

      blind = user(audit: true, read: { doctors => "all" }, email: "blind@example.com")
      second = Organizations::Project.create!(name: "Second")
      far_patients = publish(second.models.create!(name: "Patient", identifier: "patients"))
      elsewhere = user(audit: true, read: { doctors => "all", far_patients => "all" }, email: "elsewhere@example.com")
      [ blind, elsewhere ].each { |reader| assert_equal({ "changed" => [], "links_hidden" => true }, shown.(reader)) }

      update(doctor, { "patients_remove_ids" => [ mine.id, theirs.id ] })
      assert_equal [ [ mine.id, "removed" ] ], shown.(member)["links"].map { |link| link.values_at("target_id", "change") }
      assert shown.(member)["links_hidden"]
      patients.update_columns(published_at: nil)
      assert_equal({ "changed" => [], "links_hidden" => true }, shown.(every))
    end
  end

  test "the link cut comes before count, pluck and search, for a reader with all or only own on the event's model" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors, patients, = publish_doctors_patients(owned_doctors: true)
      member = user(audit: true, read: { doctors => "own" })
      everyone = user(audit: true, read: { doctors => "all" }, email: "every@example.com")
      doctor = create(doctors, {}, actor: member)
      patient = entry(patients).create!
      update(doctor, { "patients_add_ids" => [ patient.id ] })
      search = [ "EXISTS (SELECT 1 FROM json_each(diff, '$.links') WHERE json_extract(value, '$.target_id') = ?)", patient.id ]
      assert Organizations::AuditEvent.where(model_id: doctors.id).where(search).exists?

      [ member, everyone ].each do |reader|
        events = Organizations::RecordHistory.new(reader).events
        assert_equal 2, events.count
        assert_equal 0, events.where(search).count
        assert_equal 1, events.where("json_extract(diff, '$.links_hidden') = 1").count
        assert(events.pluck(:diff).map { |diff| diff.is_a?(String) ? JSON.parse(diff) : diff }.none? { |diff| diff.key?("links") })
      end
    end
  end

  test "a junction row's extras show only with all on the junction model, before count, pluck and search" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors, patients, junction, = publish_doctors_patients
      junction.model_attributes.create!(name: "Since", identifier: "since", kind: "text", history_values: true)
      junction.model_attributes.create!(name: "Note", identifier: "note", kind: "text")
      publish(junction)
      rows = entry(junction)
      this_col, other_col = entry(doctors).junction_columns(entry(doctors).link_rules.first)
      doctor, patient = create(doctors), entry(patients).create!
      assert rows.new.persist_payload({ this_col => doctor.id, other_col => patient.id, "since" => "2026", "note" => "Private" }, actor: admin, create: true)

      ends = { doctors => "all", patients => "all" }
      blind = user(audit: true, read: ends)
      far_junction = publish(Organizations::Project.create!(name: "Second").models.create!(name: "Visit", identifier: junction.identifier))
      elsewhere = user(audit: true, read: ends.merge(far_junction => "all"), email: "elsewhere@example.com")
      seeing = user(audit: true, read: ends.merge(junction => "all"), email: "seeing@example.com")
      extras = { "changed" => %w[ since note ], "values" => { "since" => [ nil, "2026" ] } }
      links = ->(reader, model, record) { Organizations::RecordHistory.new(reader).for_record(model, record.id).first.diff }

      [ [ doctors, doctor, patients, patient ], [ patients, patient, doctors, doctor ] ].each do |model, record, other, target|
        [ blind, elsewhere ].each do |reader|
          diff = links.(reader, model, record)
          assert_equal [ [ other.id, target.id, "added" ] ], diff["links"].map { |link| link.values_at("target_model_id", "target_id", "change") }
          assert(diff["links"].none? { |link| link.key?("changed") || link.key?("values") })
          assert diff["link_extras_hidden"]
          assert_not diff.key?("links_hidden")
        end
        diff = links.(seeing, model, record)
        assert_equal extras, diff["links"].first.slice("changed", "values")
        assert_not diff.key?("link_extras_hidden")
      end

      search = "EXISTS (SELECT 1 FROM json_each(diff, '$.links') WHERE json_extract(value, '$.values.since[1]') = '2026')"
      assert_equal 2, Organizations::RecordHistory.new(seeing).events.where(search).count
      events = Organizations::RecordHistory.new(blind).events
      assert_equal 0, events.where(search).count
      assert_equal 2, events.where("json_extract(diff, '$.link_extras_hidden') = 1").count
      assert_not_includes events.pluck(:diff).to_json, "since"
    end
  end

  test "another tenant's link events never appear" do
    seed_tenant
    seed_other

    ids = Tenancy::Record.with_tenant("otherorg") do
      doctors, patients, = publish_doctors_patients
      doctor = create(doctors)
      update(doctor, { "patients_add_ids" => [ entry(patients).create!.id ] })
      [ doctors.id, doctor.id ]
    end

    Tenancy::Record.with_tenant("modelorg") do
      doctors, patients, = publish_doctors_patients
      doctor = create(doctors)
      entry(patients).create!
      assert_equal ids, [ doctors.id, doctor.id ]

      history = Organizations::RecordHistory.new(user(audit: true, read: { doctors => "all", patients => "all" }))
      assert_equal [ { "changed" => [] } ], history.for_record(doctors, doctor.id).map(&:diff)
      assert_equal 1, history.events.count
    end
  end

  test "the query budget does not grow with events or records" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      notes = publish_notes(owned: true)
      tasks = publish_named("Task", "tasks")
      reader = user(audit: true, read: { notes => "own", tasks => "all" })
      note = create(notes, { "title" => "Mine" }, actor: reader)
      create(tasks)

      # Permissões, modelos, contagem e página; permissões, modelo e eventos do registro.
      load_page = lambda do
        page_reader, record_reader = Organizations::User.find(reader.id), Organizations::User.find(reader.id)
        assert_queries_count(4) { Formable::Page.new(Organizations::RecordHistory.new(page_reader).events).records.to_a }
        assert_queries_count(3) { Organizations::RecordHistory.new(record_reader).for_record(notes, note.id).to_a }
      end
      load_page.call

      5.times { |index| create(notes, { "title" => "More #{index}" }, actor: reader) }
      3.times { create(tasks) }
      update(note, { "amount" => "4" }, actor: reader)
      load_page.call
    end
  end

  private
  def entry(model) = Organizations::Model::Entry.for(model.reload)

  def admin = Organizations::User.order(:id).first

  def create(model, payload = {}, actor: admin)
    record = entry(model).new
    assert record.persist_payload(payload, actor:, create: true)
    record
  end

  def update(record, payload, actor: admin)
    assert record.persist_payload(payload, actor:, create: false)
  end

  def mark(model, identifier)
    model.model_attributes.find_by!(identifier:).update!(history_values: true)
    publish(model)
  end

  # Um usuário só com o que o teste dá: `audit:read`, `read` (ou outra ação) por modelo com o escopo, e
  # tuplas extras `[projeto, recurso, escopo]`.
  def user(audit: false, read: {}, action: "read", extra: [], email: "reader@example.com")
    role = Organizations::Role.create!(name: "Role #{email}")
    role.permissions.create!(project: "*", resource: "audit", action: "read", scope: "all") if audit
    read.each { |model, scope| role.permissions.create!(project: model.project.identifier, resource: model.identifier, action:, scope:) }
    extra.each { |project, resource, scope| role.permissions.create!(project:, resource:, action:, scope:) }
    group = Organizations::Group.create!(name: "Group #{email}")
    group.group_roles.create!(role:)
    Organizations::User.create!(first_name: "Re", last_name: "Ader", email:, password: "password", skip_default_group: true).tap do |user|
      user.memberships.create!(group:)
    end
  end
end
