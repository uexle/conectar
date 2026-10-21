require "test_helper"

class Organizations::ModelAttributeTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  teardown { destroy_tenant "modelorg" }

  test "accepts a chosen identifier and assigns position" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      first = model.model_attributes.create!(name: "Title", identifier: "Title", kind: "text")
      second = model.model_attributes.create!(name: "Score", identifier: "score", kind: "integer")

      assert_equal "title", first.identifier
      assert_equal 1, first.position
      assert_equal 2, second.position
    end
  end

  test "normalizes identifier from the name and avoids collisions" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      first = model.model_attributes.create!(name: "Due Date", kind: "text")
      second = model.model_attributes.create!(name: "Due Date", kind: "text")
      reserved = model.model_attributes.create!(name: "Id", kind: "text")

      assert_equal "due_date", first.identifier
      assert_equal "due_date_2", second.identifier
      assert_equal "field_id", reserved.identifier
    end
  end

  test "rejects reserved identifiers, duplicates, and one-to-many relations" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      duplicate = model.model_attributes.build(name: "Other", identifier: "title", kind: "text")
      reserved = model.model_attributes.build(name: "Id", identifier: "id", kind: "text")
      owner_column = model.model_attributes.build(name: "Owner", identifier: "owned_by", kind: "relation", cardinality: "n_to_one", related_model: model)
      many = model.model_attributes.build(name: "Items", identifier: "items", kind: "relation", cardinality: "one_to_many", related_model: model)

      assert_not duplicate.valid?
      assert duplicate.errors.of_kind?(:identifier, :taken)
      assert_not reserved.valid?
      assert reserved.errors.of_kind?(:identifier, :reserved)
      assert_not owner_column.valid?
      assert owner_column.errors.of_kind?(:identifier, :reserved)
      assert_not many.valid?
      assert many.errors.of_kind?(:cardinality, :inclusion)
    end
  end

  test "keeps a relation inside the same project" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      other = Organizations::Project.create!(name: "Other")
      foreign = other.models.create!(name: "Invoice", identifier: "invoices")
      relation = model.model_attributes.build(
        name: "Invoice",
        identifier: "invoice",
        kind: "relation",
        cardinality: "n_to_one",
        related_model: foreign
      )

      assert_not relation.valid?
      assert relation.errors.of_kind?(:related_model, :different_project)
    end
  end

  test "locks applied shape and optional new fields after publish" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      title = model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      assert model.publish_later
      model.apply_publication!
      title.reload

      title.identifier = "heading"
      assert_not title.valid?
      assert title.errors.of_kind?(:identifier, :immutable)

      assert model.model_attributes.build(name: "Notes", identifier: "notes", kind: "text", required: true).valid?, "required on a new attribute is decided by the publication, not refused up front"

      extra = model.model_attributes.create!(name: "Notes", identifier: "notes", kind: "text")
      extra.destroy
      assert extra.destroyed?
      assert_not title.destroy
      assert title.errors.of_kind?(:base, :applied)
    end
  end

  test "requires enumeration values and one-to-one uniqueness" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      empty = model.model_attributes.build(name: "Status", identifier: "status", kind: "enumeration")
      filled = model.model_attributes.create!(
        name: "Status",
        identifier: "status",
        kind: "enumeration",
        enum_values: [ "open", "closed" ]
      )
      one_to_one = model.model_attributes.create!(
        name: "Profile",
        identifier: "profile",
        kind: "relation",
        cardinality: "one_to_one",
        related_model: model
      )

      duplicate = model.model_attributes.build(
        name: "State",
        identifier: "state",
        kind: "enumeration",
        enum_values: [ { "value" => "open", "color" => "success" }, { "value" => "open", "color" => "error" } ]
      )

      assert_not empty.valid?
      assert empty.errors.of_kind?(:enum_values, :blank)
      assert_not duplicate.valid?
      assert duplicate.errors.of_kind?(:enum_values, :taken)
      assert_equal %w[ open closed ], filled.enum_value_names
      assert_equal "ghost", filled.enum_color_map["open"]

      painted = model.model_attributes.create!(
        name: "Tone",
        identifier: "tone",
        kind: "enumeration",
        enum_values: [ { "value" => "live", "color" => "primary" }, { "value" => "idle", "color" => "neutral" } ]
      )
      assert_equal "primary", painted.enum_color_map["live"]
      assert_equal "neutral", painted.enum_color_map["idle"]
      assert one_to_one.unique?
    end
  end

  test "provisions a named junction with an inverse" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors = project.models.create!(name: "Doctor", identifier: "doctors")
      patients = project.models.create!(name: "Patient", identifier: "patients")
      relation = doctors.model_attributes.create!(
        name: "Patients",
        kind: "relation",
        cardinality: "n_to_n",
        related_model: patients,
        required: true,
        junction_name: "Consulta"
      )
      junction = Organizations::Model.find(relation.junction_model_id)
      extra = junction.model_attributes.create!(name: "Starts at", kind: "datetime")
      inverse = patients.model_attributes.find_by!(cardinality: "n_to_n")

      assert_equal "Consulta", junction.name
      assert junction.junction?
      assert_equal doctors.owned?, junction.owned?
      assert_not relation.reload.required?
      assert_not relation.persistable_column?
      assert_equal 2, junction.junction_endpoints.size
      assert extra.persisted?
      assert inverse.applied_at
      assert_equal junction.id, inverse.junction_model_id
    end
  end

  test "rejects nested many-to-many and a junction as the target" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors = project.models.create!(name: "Doctor", identifier: "doctors")
      patients = project.models.create!(name: "Patient", identifier: "patients")
      relation = doctors.model_attributes.create!(
        name: "Patients",
        kind: "relation",
        cardinality: "n_to_n",
        related_model: patients
      )
      junction = Organizations::Model.find(relation.junction_model_id)
      nested = junction.model_attributes.build(
        name: "Other",
        kind: "relation",
        cardinality: "n_to_n",
        related_model: patients
      )
      pointed = patients.model_attributes.build(
        name: "Link",
        kind: "relation",
        cardinality: "n_to_n",
        related_model: junction
      )

      assert_not nested.valid?
      assert nested.errors.of_kind?(:cardinality, :inclusion)
      assert_not pointed.valid?
      assert pointed.errors.of_kind?(:related_model, :junction)
    end
  end

  test "destroying a draft many-to-many removes the junction" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors = project.models.create!(name: "Doctor", identifier: "doctors")
      patients = project.models.create!(name: "Patient", identifier: "patients")
      relation = doctors.model_attributes.create!(
        name: "Patients",
        kind: "relation",
        cardinality: "n_to_n",
        related_model: patients
      )
      junction_id = relation.junction_model_id
      inverse = patients.model_attributes.find_by!(cardinality: "n_to_n")

      assert relation.destroy
      assert_not Organizations::Model.exists?(junction_id)
      assert_not Organizations::ModelAttribute.exists?(inverse.id)
    end
  end

  test "self many-to-many gets two foreign keys and no inverse" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors = project.models.create!(name: "Doctor", identifier: "doctors")
      relation = doctors.model_attributes.create!(
        name: "Peers",
        kind: "relation",
        cardinality: "n_to_n",
        related_model: doctors
      )
      junction = Organizations::Model.find(relation.junction_model_id)
      endpoints = junction.junction_endpoints

      assert_equal 2, endpoints.size
      assert_equal 1, doctors.model_attributes.where(cardinality: "n_to_n").count
      assert_not endpoints.first.destroy
      assert endpoints.first.errors.of_kind?(:base, :junction_endpoint)
    end
  end

  test "keeps applied enumeration names and allows color changes" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      status = model.model_attributes.create!(
        name: "Status",
        identifier: "status",
        kind: "enumeration",
        enum_values: [ { "value" => "open", "color" => "ghost" }, { "value" => "closed", "color" => "ghost" } ]
      )
      status.update_columns(applied_at: Time.current)

      assert status.update(enum_values: [
        { "value" => "open", "color" => "success" },
        { "value" => "closed", "color" => "error" }
      ])
      assert_equal "success", status.enum_color_map["open"]

      status.enum_values = [ { "value" => "open", "color" => "success" } ]
      assert_not status.valid?
      assert status.errors.of_kind?(:enum_values, :append_only)
    end
  end

  test "an applied enumeration accepts new values at the end only" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      status = model.model_attributes.create!(name: "Status", identifier: "status", kind: "enumeration", enum_values: %w[ open closed ])
      status.update_columns(applied_at: Time.current)

      assert status.update(enum_values: [ { "value" => "open", "color" => "ghost" }, { "value" => "closed", "color" => "ghost" }, { "value" => "paused", "color" => "warning" } ])
      assert_equal %w[ open closed paused ], status.reload.enum_value_names
      assert_equal "warning", status.enum_color_map["paused"]

      [ %w[ closed open paused ], %w[ open shut paused ], %w[ open paused ], %w[ new open closed paused ] ].each do |names|
        status.enum_values = names
        assert_not status.valid?, names.inspect
        assert status.errors.of_kind?(:enum_values, :append_only), names.inspect
      end
    end
  end

  test "an applied attribute can only be relaxed" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      code = model.model_attributes.create!(name: "Code", identifier: "code", kind: "text", required: true, unique: true)
      note = model.model_attributes.create!(name: "Note", identifier: "note", kind: "text")
      publish(model)
      code.reload
      note.reload

      assert code.relaxable_required?
      assert code.relaxable_unique?
      assert code.update(required: false, unique: false)
      assert code.shape_pending?
      assert code.applied_required?
      assert code.applied_unique?
      assert code.update(required: true, unique: true), "going back to what is applied is not tightening"

      assert_not note.relaxable_required?
      assert note.tightenable_required?
      assert note.update(required: true), "making it required is decided by the publication"
      assert note.shape_pending?
      assert_not note.applied_required?
      note.reload
      assert note.tightenable_unique?
      assert note.update(unique: true), "making it unique is decided by the publication"
      assert note.shape_pending?
      assert_not note.applied_unique?

      photo = model.model_attributes.create!(name: "Photo", identifier: "photo", kind: "file")
      photo.update_columns(applied_at: Time.current, applied_shape: photo.desired_shape)
      assert_not photo.tightenable_unique?
      assert_not photo.update(unique: true)
      assert photo.errors.of_kind?(:unique, :immutable)
    end
  end

  test "a backfill value lives only while the request to make the attribute required does" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      note = model.model_attributes.create!(name: "Note", identifier: "note", kind: "text")
      assert model.publish_later
      model.apply_publication!
      note.reload

      assert note.update(required: true, backfill_value: "none")
      assert_equal "none", note.reload.backfill_value
      assert note.update(required: false)
      assert_nil note.reload.backfill_value, "undoing the request drops the value"

      photo = model.model_attributes.create!(name: "Photo", identifier: "photo", kind: "file")
      photo.update_columns(applied_at: Time.current, applied_shape: photo.desired_shape)
      assert_not photo.update(required: true, backfill_value: "x") && photo.reload.backfill_value.present?
    end
  end

  test "one-to-one can become many-to-one but never the other way, and drops the unique flag" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      company = project.models.create!(name: "Company", identifier: "companies")
      publish(company)
      model = project.models.create!(name: "Customer", identifier: "customers")
      one = model.model_attributes.create!(name: "Company", identifier: "company", kind: "relation", cardinality: "one_to_one", related_model: company)
      many = model.model_attributes.create!(name: "Parent", identifier: "parent", kind: "relation", cardinality: "n_to_one", related_model: company)
      publish(model)
      one.reload
      many.reload

      assert one.unique?
      assert one.relaxable_cardinality?
      assert_not one.relaxable_unique?, "a one-to-one is relaxed through its cardinality"
      assert one.update(cardinality: "n_to_one")
      assert_not one.unique?
      assert_equal "one_to_one", one.applied_cardinality
      assert one.applied_unique?

      assert many.tightenable_cardinality?
      assert many.update(cardinality: "one_to_one"), "N:1 to 1:1 is decided by the publication"
      assert many.unique?
      assert_equal "n_to_one", many.applied_cardinality
      assert_not many.applied_unique?

      many.reload
      assert_not many.update(cardinality: "n_to_n")
      assert many.errors.of_kind?(:cardinality, :immutable)
    end
  end

  test "the ends of an auxiliary relation stay required" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors = project.models.create!(name: "Doctor", identifier: "doctors")
      patients = project.models.create!(name: "Patient", identifier: "patients")
      relation = doctors.model_attributes.create!(name: "Patients", identifier: "patients", kind: "relation", cardinality: "n_to_n", related_model: patients)
      publish(doctors)
      junction = Organizations::Model.find(relation.junction_model_id).reload

      endpoint = junction.junction_endpoints.first
      assert endpoint.required?
      assert_not endpoint.relaxable_required?
      endpoint.required = false
      assert_not endpoint.valid?
      assert endpoint.errors.of_kind?(:required, :immutable)
      assert_not relation.reload.relaxable_unique?
    end
  end

  test "a default value must fit the type and is refused where it makes no sense" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      count = 0
      build = ->(kind, default, **extra) { model.model_attributes.build(name: "Field #{count += 1}", kind:, default_value: default, **extra) }

      [ [ "text", "hello" ], [ "integer", "-3" ], [ "decimal", "1.5" ], [ "boolean", "false" ], [ "date", "2026-10-21" ] ].each do |kind, default|
        attribute = build.(kind, default); assert attribute.valid?, "#{kind} #{default} #{attribute.errors.full_messages}"
      end
      assert build.("enumeration", "open", enum_values: %w[ open closed ]).valid?
      assert build.("text", "  ").tap(&:valid?).default_value.nil?

      [ [ "integer", "1.5" ], [ "integer", "x" ], [ "decimal", "1,5" ], [ "boolean", "yes" ], [ "date", "21/10/2026" ], [ "date", "2026-13-40" ] ].each do |kind, default|
        attribute = build.(kind, default)
        assert_not attribute.valid?, "#{kind} #{default}"
        assert attribute.errors.of_kind?(:default_value, :invalid_for_kind)
      end
      missing = build.("enumeration", "paused", enum_values: %w[ open closed ])
      assert_not missing.valid?
      assert missing.errors.of_kind?(:default_value, :invalid_for_kind)

      %w[ datetime file ].each do |kind|
        attribute = build.(kind, "2026-10-21")
        assert_not attribute.valid?
        assert attribute.errors.of_kind?(:default_value, :not_allowed)
      end
      relation = build.("relation", "1", cardinality: "n_to_one", related_model: model)
      assert_not relation.valid?
      assert relation.errors.of_kind?(:default_value, :not_allowed)

      unique = build.("text", "hello", unique: true)
      assert_not unique.valid?
      assert unique.errors.of_kind?(:default_value, :unique_conflict)
    end
  end

  test "changing the default is metadata: it needs no publication and old rows stay" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      points = model.model_attributes.create!(name: "Points", identifier: "points", kind: "integer")
      assert model.publish_later
      model.apply_publication!
      model.reload
      klass = Organizations::Model::Entry.for(model)
      old = klass.create!

      assert points.reload.update(default_value: "7")
      assert_not model.reload.unpublished_changes?
      assert_not points.shape_pending?
      assert_equal 7, Organizations::Model::Entry.for(model).new_with_defaults.points
      assert_nil old.reload.points
    end
  end

  test "publishing stores what was applied and an attribute is unpublished until it matches" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      code = model.model_attributes.create!(name: "Code", identifier: "code", kind: "text", unique: true)
      assert code.unpublished?
      assert_nil code.applied_shape

      assert model.publish_later
      model.apply_publication!
      code.reload

      assert_equal({ "required" => false, "unique" => true, "cardinality" => nil }, code.applied_shape)
      assert_not code.unpublished?

      code.update_columns(required: true)
      assert code.shape_pending?
      assert code.unpublished?
      assert code.applied?, "a pending change is not a never applied attribute"
      assert model.reload.unpublished_changes?
    end
  end

  test "a row applied without a snapshot counts as up to date" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      legacy = model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      legacy.update_columns(applied_at: Time.current, applied_shape: nil)

      assert_not legacy.unpublished?

      born_applied = model.model_attributes.create!(name: "Notes", identifier: "notes", kind: "text", applied_at: Time.current)
      assert_equal({ "required" => false, "unique" => false, "cardinality" => nil }, born_applied.applied_shape)
    end
  end

  test "the migration fills the snapshot of what is already applied" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      other = project.models.create!(name: "Company", identifier: "companies")
      model.model_attributes.create!(name: "Code", identifier: "code", kind: "text", unique: true)
      model.model_attributes.create!(name: "Company", identifier: "company", kind: "relation", cardinality: "n_to_one", related_model: other)
      assert model.publish_later
      model.apply_publication!
      pending = model.model_attributes.create!(name: "Notes", identifier: "notes", kind: "text")

      connection = Organizations::ModelAttribute.connection
      connection.remove_column(:organizations_model_attributes, :applied_shape)
      load Rails.root.join("db/tenants_migrate/20261020130000_add_applied_shape_to_organizations_model_attributes.rb")
      ActiveRecord::Migration.suppress_messages { AddAppliedShapeToOrganizationsModelAttributes.new.exec_migration(connection, :up) }
      Organizations::ModelAttribute.reset_column_information

      assert_equal({ "required" => false, "unique" => true, "cardinality" => nil }, model.model_attributes.find_by!(identifier: "code").applied_shape)
      assert_equal({ "required" => false, "unique" => false, "cardinality" => "n_to_one" }, model.model_attributes.find_by!(identifier: "company").applied_shape)
      assert_nil pending.reload.applied_shape, "an attribute that was never applied has no snapshot"
      assert_not model.model_attributes.find_by!(identifier: "code").unpublished?
    end
  end

  private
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

  def publish(model)
    assert model.publish_later
    model.apply_publication!
    model.reload
    assert model.publication_published?
  end

  def project
    Organizations::Project.order(:id).first
  end
end
