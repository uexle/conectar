require "test_helper"
require "turbo/broadcastable/test_helper"

class Organizations::ModelTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include Turbo::Broadcastable::TestHelper

  self.use_transactional_tests = false

  teardown do
    destroy_tenant "modelorg"
    Platform::Organization.where(slug: "modelorg").delete_all
  end

  test "stores a chosen identifier on a draft" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Customer", identifier: "Customers")

      assert_equal "customers", model.identifier
      assert model.publication_draft?
      assert_nil model.published_at
    end
  end

  test "assigns identifier from the name and a token" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Anotação")

      assert_match(/\Aanotacao_[a-z0-9]{6}\z/, model.identifier)
      assert model.publication_draft?
    end
  end

  test "reorders the fields at once: the records and the default display field follow, nothing to publish" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      title = model.model_attributes.create!(name: "Title", kind: "text")
      code = model.model_attributes.create!(name: "Code", kind: "text")
      amount = model.model_attributes.create!(name: "Amount", kind: "integer")
      assert model.publish_later
      model.apply_publication!
      model.reload
      record = Organizations::Model::Entry.for(model).create!(title: "T", code: "C")
      version = model.catalog_version

      assert model.reorder_attributes([ amount.id, code.id, title.id ].map(&:to_s))

      assert_equal [ amount.id, code.id, title.id ], model.model_attributes.map(&:id)
      assert_operator model.reload.catalog_version, :>, version
      assert_not model.unpublished_changes?
      entry = Organizations::Model::Entry.for(model)
      assert_equal %w[ amount code title ], entry.catalog_rules.map { |rule| rule[:identifier] }
      assert_equal "C", entry.find(record.id).display_label
    end
  end

  test "refuses an order that is not every field of the model once, and keeps a junction's ends first" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors = project.models.create!(name: "Doctor", identifier: "doctors")
      patients = project.models.create!(name: "Patient", identifier: "patients")
      title = doctors.model_attributes.create!(name: "Title", kind: "text")
      code = doctors.model_attributes.create!(name: "Code", kind: "text")
      other = patients.model_attributes.create!(name: "Name", kind: "text")

      [ [ title.id ], [ title.id, title.id ], [ title.id, code.id, other.id ], [ title.id, other.id ], [] ].each do |ids|
        assert_not doctors.reorder_attributes(ids), ids.inspect
        assert_includes doctors.errors[:base], "Send every field of this table once, in the new order."
        doctors.errors.clear
      end
      assert_equal [ title.id, code.id ], doctors.reload.model_attributes.map(&:id)

      relation = doctors.model_attributes.new(name: "Patients", kind: "relation", cardinality: "n_to_n", related_model: patients)
      assert relation.save_with_junction
      junction = Organizations::Model.find(relation.junction_model_id)
      ends = junction.junction_endpoints
      hour = junction.model_attributes.create!(name: "Hour", kind: "text")
      room = junction.model_attributes.create!(name: "Room", kind: "text")

      junction.update_columns(publication_status: "publishing")
      assert_not junction.reorder_attributes([ room.id, hour.id ])
      assert_includes junction.errors[:base], "Publishing is already in progress."
      junction.errors.clear
      junction.update_columns(publication_status: "draft")

      assert_not junction.reorder_attributes([ room.id, hour.id, *ends.map(&:id) ])
      assert junction.reorder_attributes([ room.id, hour.id ])
      assert_equal [ *ends.map(&:id), room.id, hour.id ], junction.reload.model_attributes.map(&:id)
    end
  end

  test "flags unpublished drafts and pending attributes" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      draft = project.models.create!(name: "Customer", identifier: "customers")
      assert draft.unpublished_changes?

      published = publish_model("invoices")
      assert_not published.unpublished_changes?

      published.model_attributes.create!(name: "Title", kind: "text")
      assert published.reload.unpublished_changes?
    end
  end

  test "rejects reserved and duplicate identifiers" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      project.models.create!(name: "Customer", identifier: "customers")
      duplicate = project.models.build(name: "Other", identifier: "customers")
      reserved = project.models.build(name: "Models", identifier: "models")
      short = project.models.build(name: "X", identifier: "x")

      assert_not duplicate.valid?
      assert duplicate.errors.of_kind?(:identifier, :taken)
      assert_not reserved.valid?
      assert reserved.errors.of_kind?(:identifier, :reserved)
      assert_not short.valid?
      assert short.errors.of_kind?(:identifier, :invalid)
    end
  end

  test "keeps identifier and owned flag after the first publish" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = publish_model("customers", owned: true)

      model.identifier = "clients"
      assert_not model.valid?
      assert model.errors.of_kind?(:identifier, :immutable)

      model.reload.owned = false
      assert_not model.valid?
      assert model.errors.of_kind?(:owned, :immutable)
    end
  end

  test "removes a draft and keeps a published model" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      draft = project.models.create!(name: "Draft", identifier: "drafts")
      published = publish_model("customers")

      assert draft.remove
      assert_not Organizations::Model.exists?(draft.id)
      assert_not published.remove
      assert published.errors.of_kind?(:base, :published)
      assert Organizations::Model.exists?(published.id)
    end
  end

  test "enqueues publication and refuses a second in-flight publish" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Customer", identifier: "customers")

      assert_enqueued_with(job: Organizations::PublishModelJob) do
        assert model.publish_later
      end
      assert model.publication_publishing?
      assert_not model.publish_later
      assert model.errors.of_kind?(:base, :publishing)
    end
  end

  test "each step of a publication signals a refresh to the model's builders only" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      other = project.models.create!(name: "Order", identifier: "orders")
      stream = Organizations::Model.stream_name(model.id, :structure)
      assert_equal "modelorg:structure:#{model.id}", stream

      assert_no_turbo_stream_broadcasts(stream) { perform_enqueued_jobs(only: Turbo::Streams::BroadcastStreamJob) { assert other.publish_later } }
      assert_turbo_stream_broadcasts(stream, count: 1) { perform_enqueued_jobs(only: Turbo::Streams::BroadcastStreamJob) { assert model.publish_later } }
      assert_turbo_stream_broadcasts(stream, count: 1) { perform_enqueued_jobs(only: Turbo::Streams::BroadcastStreamJob) { assert model.apply_publication! } }
      assert model.reload.publication_published?
      assert_empty capture_turbo_stream_broadcasts(stream) { perform_enqueued_jobs(only: Turbo::Streams::BroadcastStreamJob) { assert_nil model.apply_publication! } }

      model.model_attributes.create!(name: "Name", kind: "text")
      assert model.publish_later
      model.define_singleton_method(:bump_catalog_version) { raise "disk full" }
      assert_turbo_stream_broadcasts(stream, count: 1) do
        perform_enqueued_jobs(only: Turbo::Streams::BroadcastStreamJob) { assert_equal false, model.apply_publication! }
      end
      assert model.reload.publication_error?
      assert_equal "disk full", model.publication_error
    end
  end

  test "publishes beyond the test plan limit on the standard plan" do
    Platform::Organization.create!(
      name: "Acme",
      slug: "modelorg",
      created_by: platform_users(:one),
      plan: "standard",
      status: "success"
    )
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      Organizations::Model::PLAN_LIMIT.times do |index|
        mark_published(project.models.create!(name: "Model #{index}", identifier: "m#{index}"))
      end
      extra = project.models.create!(name: "Overflow", identifier: "overflow")

      assert extra.publish_later
    end
  end

  test "refuses publish when the tenant is at the plan limit" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      Organizations::Model::PLAN_LIMIT.times do |index|
        mark_published(project.models.create!(name: "Model #{index}", identifier: "m#{index}"))
      end
      overflow = project.models.create!(name: "Overflow", identifier: "overflow")

      assert_not overflow.publish_later
      assert overflow.errors.of_kind?(:base, :plan_limit)
    end
  end

  test "plan limit ignores junction models" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      (Organizations::Model::PLAN_LIMIT - 1).times do |index|
        mark_published(project.models.create!(name: "Model #{index}", identifier: "m#{index}"))
      end
      doctors = project.models.create!(name: "Doctor", identifier: "doctors")
      patients = project.models.create!(name: "Patient", identifier: "patients")
      assert doctors.model_attributes.new(name: "Patients", kind: "relation", cardinality: "n_to_n", related_model: patients).save_with_junction

      assert doctors.publish_later
      doctors.apply_publication!
      assert_equal Organizations::Model::PLAN_LIMIT, Organizations::Model.counted_toward_plan_limit.count
      assert project.models.find_by!(junction: true).publication_published?

      overflow = project.models.create!(name: "Overflow", identifier: "overflow")
      assert_not overflow.publish_later
      assert overflow.errors.of_kind?(:base, :plan_limit)
    end
  end

  test "keeps junction ownership in sync with the origin" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors = project.models.create!(name: "Doctor", identifier: "doctors")
      patients = project.models.create!(name: "Patient", identifier: "patients")
      relation = doctors.model_attributes.new(name: "Patients", kind: "relation", cardinality: "n_to_n", related_model: patients)
      assert relation.save_with_junction
      junction = Organizations::Model.find(relation.junction_model_id)

      doctors.update!(owned: true)
      assert junction.reload.owned?
      junction.owned = false
      assert_not junction.valid?
      assert junction.errors.of_kind?(:owned, :immutable)
      assert_includes project.models.catalog, doctors
      assert_not_includes project.models.catalog, junction
    end
  end

  test "refuses to publish a draft junction on its own" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors = project.models.create!(name: "Doctor", identifier: "doctors")
      patients = project.models.create!(name: "Patient", identifier: "patients")
      relation = doctors.model_attributes.new(name: "Patients", kind: "relation", cardinality: "n_to_n", related_model: patients)
      assert relation.save_with_junction
      junction = Organizations::Model.find(relation.junction_model_id)

      assert_not junction.publish_later
      assert junction.errors.of_kind?(:base, :origin)
    end
  end

  test "keeps a published model live while republishing and after a failed republish" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = publish_model("customers")
      model.model_attributes.create!(name: "Notes", identifier: "notes", kind: "text")

      assert_equal %w[ customers ], Organizations::Model.published_identifiers

      assert model.publish_later
      assert model.reload.publication_publishing?
      assert model.live?
      assert_equal %w[ customers ], Organizations::Model.published_identifiers
      assert Organizations::Model::Entry.for(model)

      model.update_columns(publication_status: "publishing")
      Organizations::Model::Entry.for(model).create!
      model.model_attributes.find_by!(identifier: "notes").update_columns(required: true)
      assert_not model.apply_publication!
      assert model.reload.publication_error?
      assert model.live?
      assert model.unpublished_changes?
      assert_equal %w[ customers ], Organizations::Model.published_identifiers
      assert Organizations::Model::Entry.for(model)
      assert_includes Organizations::Model.counted_toward_plan_limit, model
    end
  end

  test "keeps a never published model out of the live set" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Draft", identifier: "drafts")
      model.update_columns(publication_status: "publishing")
      assert_empty Organizations::Model.published_identifiers
      assert_not model.live?
      assert_includes Organizations::Model.counted_toward_plan_limit, model

      model.update_columns(publication_status: "error")
      assert_empty Organizations::Model.published_identifiers
      assert_not_includes Organizations::Model.counted_toward_plan_limit, model
      assert_raises(ArgumentError) { Organizations::Model::Entry.for(model) }
    end
  end

  private
  test "the publication cycle is audited, a draft and its attributes are not" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      owner = Organizations::User.sole
      Current.session = owner.sessions.create!
      Current.source = "web"
      Organizations::AuditEvent.delete_all

      draft = project.models.create!(name: "Draft", identifier: "drafts")
      draft.model_attributes.create!(name: "Title", kind: "text")
      model = project.models.create!(name: "Invoices", identifier: "invoices")
      model.model_attributes.create!(name: "Number", identifier: "number", kind: "text")
      model.model_attributes.create!(name: "Amount", identifier: "amount", kind: "integer")
      assert_empty Organizations::AuditEvent.all, "drafts and attributes leave no event"

      assert model.publish_later
      requested = Organizations::AuditEvent.sole
      assert_equal "model.publish_requested", requested.action
      assert_equal [ "web", owner.audit_label, "Invoices" ], [ requested.source, requested.actor_label, requested.auditable_label ]

      Current.reset
      Organizations::PublishModelJob.perform_now(model)
      published = Organizations::AuditEvent.find_by!(action: "model.published")
      assert_equal [ "job", "system", nil ], [ published.source, published.actor_label, published.actor_id ]
      assert_equal({ "requested_by" => owner.audit_label, "operations" => [ { "type" => "create_table", "attributes" => [ "number", "amount" ] } ] }, published.metadata)
      assert_operator published.id, :>, requested.id

      assert draft.remove
      deleted = Organizations::AuditEvent.find_by!(action: "model.deleted")
      assert_equal "Draft", deleted.auditable_label
      assert_equal 3, Organizations::AuditEvent.count
    ensure
      Current.reset
    end
  end

  test "a failed publication leaves a failure event with the error" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = publish_model("customers")
      model.model_attributes.create!(name: "Notes", identifier: "notes", kind: "text")
      model.update_columns(publication_status: "publishing")
      Organizations::Model::Entry.for(model).create!
      model.model_attributes.find_by!(identifier: "notes").update_columns(required: true)
      Organizations::AuditEvent.delete_all

      assert_not model.apply_publication!

      event = Organizations::AuditEvent.sole
      assert_equal [ "model.publication_failed", "failure", "customers".capitalize ], [ event.action, event.outcome, event.auditable_label ]
      assert_equal model.reload.publication_error, event.metadata["error"]
      assert_not event.metadata.key?("operations")
      assert_not Organizations::AuditEvent.exists?(action: "model.published")
    end
  end

  test "a published model that cannot be removed leaves no deletion event" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      published = publish_model("customers")
      Organizations::AuditEvent.delete_all

      assert_not published.remove

      assert_empty Organizations::AuditEvent.all
    end
  end

  test "the catalog version of every model moves with what the catalog reads and not with a draft" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      notes = publish_model("notes")
      other = publish_model("others")
      title = notes.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      notes.publish_later
      notes.apply_publication!
      versions = -> { Organizations::Model.order(:id).pluck(:catalog_version) }
      start = versions.call

      notes.model_attributes.create!(name: "Draft", identifier: "draft", kind: "text")
      assert_equal start, versions.call

      title.reload.update!(default_value: "untitled")
      assert_equal start.map(&:succ), versions.call

      other.reload.update!(owned: true)
      assert_equal start.map { |value| value + 2 }, versions.call

      assert_equal versions.call[notes.id.pred], notes.reload.catalog_version
    end
  end

  test "takes as display field only an applied attribute of its own with a kind that names records" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      notes = publish_model("notes")
      %w[ text integer decimal boolean date datetime enumeration ].each do |kind|
        notes.model_attributes.create!(name: "Field #{kind}", identifier: "field_#{kind}", kind:,
                                       enum_values: kind == "enumeration" ? %w[ open ] : nil)
      end
      file = notes.model_attributes.create!(name: "Photo", identifier: "photo", kind: "file")
      relation = notes.model_attributes.create!(name: "Parent", identifier: "parent", kind: "relation",
                                                cardinality: "n_to_one", related_model: notes)
      publish_now(notes)
      draft = notes.model_attributes.create!(name: "Draft", identifier: "draft", kind: "text")
      other = publish_model("others")
      foreign = other.model_attributes.create!(name: "Name", identifier: "name", kind: "text")
      publish_now(other)
      by_identifier = notes.reload.model_attributes.index_by(&:identifier)

      assert_equal %w[ field_text field_integer field_date field_enumeration ].sort,
        notes.display_attribute_choices.map(&:identifier).sort
      %w[ field_text field_integer field_date field_enumeration ].each do |identifier|
        assert notes.update(display_attribute_id: by_identifier.fetch(identifier).id), identifier
      end
      [ by_identifier.fetch("field_decimal"), by_identifier.fetch("field_boolean"), by_identifier.fetch("field_datetime"),
        file, relation, draft, foreign ].each do |attribute|
        assert_not notes.update(display_attribute_id: attribute.id), attribute.identifier
        assert notes.errors.of_kind?(:display_attribute_id, :inclusion)
        notes.reload
      end
      assert notes.update(display_attribute_id: nil)
    end
  end

  test "a display field change applies at once and leaves nothing to publish" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      notes = publish_model("notes")
      code = notes.model_attributes.create!(name: "Code", identifier: "code", kind: "integer")
      publish_now(notes)
      other = publish_model("others")
      versions = -> { Organizations::Model.order(:id).pluck(:catalog_version) }
      start = versions.call

      assert notes.reload.update(display_attribute_id: code.id)

      assert_equal start.map(&:succ), versions.call
      assert notes.reload.publication_published?
      assert_not notes.unpublished_changes?
      assert_not other.reload.unpublished_changes?
    end
  end

  def seed_tenant
    creator = platform_users(:one)
    Tenancy::Record.create_tenant("modelorg") do
      Organizations::Seed.call(
        email: creator.email,
        first_name: creator.first_name,
        last_name: creator.last_name,
        password_digest: creator.password_digest,
        project_name: "Model Org"
      )
    end
  end

  def project
    Organizations::Project.order(:id).first
  end

  def mark_published(model)
    model.update_columns(publication_status: "published", published_at: Time.current)
    model
  end

  def publish_model(identifier, owned: false)
    model = project.models.create!(name: identifier.capitalize, identifier:, owned:)
    assert model.publish_later
    model.apply_publication!
    model.reload
  end

  def publish_now(model)
    assert model.reload.publish_later
    model.apply_publication!
    model.reload
  end
end
