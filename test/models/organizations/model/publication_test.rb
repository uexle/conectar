require "test_helper"

class Organizations::Model::PublicationTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  teardown { destroy_tenant "modelorg" }

  test "creates an additive table with typed columns and no file column" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Customer", identifier: "customers", owned: true)
      company = project.models.create!(name: "Company", identifier: "companies")
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text", required: true)
      model.model_attributes.create!(name: "Photo", identifier: "photo", kind: "file")
      model.model_attributes.create!(
        name: "Company",
        identifier: "company",
        kind: "relation",
        cardinality: "one_to_one",
        related_model: company
      )
      publish(model)

      table = model.assigned_table_name
      connection = Organizations::Model.connection
      assert connection.table_exists?(table)
      assert connection.column_exists?(table, "title")
      assert connection.column_exists?(table, "company_id")
      assert connection.column_exists?(table, "owned_by_id")
      assert connection.column_exists?(table, "discarded_at")
      assert connection.index_exists?(table, "discarded_at")
      assert_not connection.column_exists?(table, "photo")
      assert connection.indexes(table).any? { |index| index.unique && index.columns == [ "company_id" ] }
      assert_equal table, model.physical_table_name
      assert model.model_attributes.where(applied_at: nil).none?
    end
  end

  test "adds an optional column later and a required one needs a default once the table has records" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      publish(model)

      notes = model.model_attributes.create!(name: "Notes", identifier: "notes", kind: "text")
      publish(model.reload)
      assert Organizations::Model.connection.column_exists?(model.assigned_table_name, "notes")
      assert notes.reload.applied_at

      Organizations::Model::Entry.for(model.reload).create!(title: "first")
      extra = model.model_attributes.create!(name: "Code", identifier: "code", kind: "text", required: true)
      publication = Organizations::Model::Publication.new(model.reload)
      assert_not publication.valid?
      assert_equal [ :required_new_needs_default ], publication.blocks.map { |block| block[:code] }
    end
  end

  test "turns owned on after publish by adding owned_by_id" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      publish(model)
      model.update!(owned: true)
      publish(model)

      assert Organizations::Model.connection.column_exists?(model.assigned_table_name, "owned_by_id")
      assert_equal [ { "type" => "add_owner_column" } ], published_operations
    end
  end

  test "publishing a many-to-many relation materializes the junction table" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors = project.models.create!(name: "Doctor", identifier: "doctors")
      patients = project.models.create!(name: "Patient", identifier: "patients")
      relation = doctors.model_attributes.new(
        name: "Patients",
        kind: "relation",
        cardinality: "n_to_n",
        related_model: patients,
        unique: true,
        junction_name: "Consulta"
      )
      assert relation.save_with_junction
      junction = Organizations::Model.find(relation.junction_model_id)
      junction.model_attributes.create!(name: "Starts at", kind: "datetime")
      publish(doctors)

      connection = Organizations::Model.connection
      doctor_table = doctors.assigned_table_name
      junction_table = junction.reload.assigned_table_name
      assert connection.table_exists?(doctor_table)
      assert_not connection.column_exists?(doctor_table, relation.column_name)
      assert connection.table_exists?(junction_table)
      assert connection.column_exists?(junction_table, "starts_at")
      assert connection.column_exists?(junction_table, "discarded_at")
      junction.junction_endpoints.each { |attribute| assert connection.column_exists?(junction_table, attribute.column_name) }
      assert connection.indexes(junction_table).any? { |index| index.unique && index.columns.size == 2 }
      assert junction.publication_published?
      assert relation.reload.applied_at
      assert_equal [ "create_table", "publish_junction" ], published_operations.map { |item| item["type"] }
      assert_equal({ "type" => "publish_junction", "model" => junction.identifier, "name" => "Consulta" }, published_operations.last)
    end
  end

  test "a many-to-many pair is not unique unless asked" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors = project.models.create!(name: "Doctor", identifier: "doctors")
      patients = project.models.create!(name: "Patient", identifier: "patients")
      relation = doctors.model_attributes.new(
        name: "Patients",
        kind: "relation",
        cardinality: "n_to_n",
        related_model: patients
      )
      assert relation.save_with_junction
      junction = Organizations::Model.find(relation.junction_model_id)
      publish(doctors)

      table = junction.reload.assigned_table_name
      assert_not Organizations::Model.connection.indexes(table).any? { |index| index.unique && index.columns.size == 2 }
    end
  end

  test "composes typed operations and describes each one" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Customer", identifier: "customers", owned: true)
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      model.model_attributes.create!(name: "Photo", identifier: "photo", kind: "file")

      first = Organizations::Model::Publication.new(model)
      assert_equal [ Organizations::Model::Publication::CreateTable ], first.operations.map(&:class)
      assert_equal [ "Create the table with 1 field" ], first.operations.map(&:description)

      publish(model)
      model.model_attributes.create!(name: "Notes", identifier: "notes", kind: "text")
      model.update_columns(owned: false)
      later = Organizations::Model::Publication.new(model.reload)
      assert_equal [ Organizations::Model::Publication::AddColumn ], later.operations.map(&:class)
      assert_equal [ "Add column Notes" ], later.operations.map(&:description)

      model.update_columns(owned: true)
      Organizations::Model.connection.remove_column(model.assigned_table_name, :owned_by_id)
      owner = Organizations::Model::Publication.new(model.reload)
      assert_equal [ Organizations::Model::Publication::AddColumn, Organizations::Model::Publication::AddOwnerColumn ], owner.operations.map(&:class)
      assert_equal "Add the owner column", owner.operations.last.description
    end
  end

  test "a many-to-many relation adds an operation for its junction" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors = project.models.create!(name: "Doctor", identifier: "doctors")
      patients = project.models.create!(name: "Patient", identifier: "patients")
      assert doctors.model_attributes.new(name: "Patients", kind: "relation", cardinality: "n_to_n", related_model: patients, junction_name: "Consulta").save_with_junction

      descriptions = Organizations::Model::Publication.new(doctors.reload).operations.map(&:description)

      assert_equal [ "Create the table with 0 fields", "Create the table of the relation Consulta" ], descriptions
    end
  end

  test "the preflight reports what blocks with a count and a sample" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      publish(model)
      Organizations::Model::Entry.for(model.reload).create!
      %w[ Code Region ].each { |name| model.model_attributes.create!(name:, kind: "text", required: true) }
      publication = Organizations::Model::Publication.new(model.reload)

      assert_not publication.valid?
      assert_equal [ { code: :required_new_needs_default, count: 2, sample: [ "Code (1)", "Region (1)" ] } ], publication.blocks
      assert_equal "2 attributes are required and the table already has records (Code (1) and Region (1)): set a default value so they can be filled.", publication.error_message
    end
  end

  test "the job runs the preflight again and does not trust the request" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      publish(model)
      notes = model.model_attributes.create!(name: "Notes", identifier: "notes", kind: "text")
      assert model.publish_later

      Organizations::Model::Entry.for(model.reload).create!
      notes.update_columns(required: true)

      assert_not model.apply_publication!
      assert model.reload.publication_error?
      assert_not Organizations::Model.connection.column_exists?(model.assigned_table_name, "notes")
      assert_nil notes.reload.applied_at
    end
  end

  test "a failure in the second operation undoes the first and keeps the model online" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      publish(model)
      one = model.model_attributes.create!(name: "One", identifier: "one", kind: "text")
      two = model.model_attributes.create!(name: "Two", identifier: "two", kind: "text", unique: true)
      assert model.publish_later

      failing_on_call(2) { assert_not model.apply_publication! }

      connection = Organizations::Model.connection
      table = model.assigned_table_name
      assert_not connection.column_exists?(table, "one"), "the first operation is undone with the second"
      assert_not connection.column_exists?(table, "two")
      assert_nil one.reload.applied_at
      assert_nil two.reload.applied_at
      assert_nil one.applied_shape
      assert model.reload.publication_error?
      assert model.live?
      assert_equal %w[ customers ], Organizations::Model.published_identifiers
      assert Organizations::Model::Entry.for(model)

      assert model.publish_later
      model.apply_publication!
      assert connection.column_exists?(table, "one")
      assert connection.column_exists?(table, "two")
      assert_equal({ "required" => false, "unique" => true, "cardinality" => nil }, two.reload.applied_shape)
    end
  end

  test "changing nullability keeps unique indexes, the owner foreign key and the integrity check, natively on SQLite 3.53 or later" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      assert_operator Gem::Version.new(SQLite3::SQLITE_VERSION), :>=, Gem::Version.new("3.53"), "ALTER COLUMN SET NOT NULL needs SQLite 3.53"
      model = project.models.create!(name: "Customer", identifier: "customers", owned: true)
      model.model_attributes.create!(name: "Code", identifier: "code", kind: "text", unique: true)
      model.model_attributes.create!(name: "Notes", identifier: "notes", kind: "text")
      publish(model)
      table = model.assigned_table_name
      connection = Organizations::Model.connection
      connection.execute("INSERT INTO #{table} (code, notes, created_at, updated_at) VALUES ('a', 'x', datetime(), datetime())")

      connection.execute("ALTER TABLE #{table} ALTER COLUMN notes SET NOT NULL")
      assert_nullability_change_kept_integrity(table, nullable: false)
      connection.execute("ALTER TABLE #{table} ALTER COLUMN notes DROP NOT NULL")
      assert_nullability_change_kept_integrity(table, nullable: true)

      # Fallback for an older SQLite: Rails rebuilds the table and must keep the same guarantees.
      connection.change_column_null(table, :notes, false)
      assert_nullability_change_kept_integrity(table, nullable: false)
    end
  end

  test "native SET NOT NULL refuses a column that still has nulls, so the preflight must count them first" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      model.model_attributes.create!(name: "Notes", identifier: "notes", kind: "text")
      publish(model)
      table = model.assigned_table_name
      connection = Organizations::Model.connection
      connection.execute("INSERT INTO #{table} (notes, created_at, updated_at) VALUES (NULL, datetime(), datetime())")

      assert_raises(ActiveRecord::StatementInvalid) { connection.execute("ALTER TABLE #{table} ALTER COLUMN notes SET NOT NULL") }
      assert connection.columns(table).find { |column| column.name == "notes" }.null
    end
  end

  test "relaxing required and unique lists two operations and changes the table only on publish" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Customer", identifier: "customers", owned: true)
      code = model.model_attributes.create!(name: "Code", identifier: "code", kind: "text", required: true, unique: true)
      model.model_attributes.create!(name: "Note", identifier: "note", kind: "text")
      publish(model)
      klass = Organizations::Model::Entry.for(model)
      klass.create!(code: "A", note: "keep")
      klass.create!(code: "B", note: nil)
      before = klass.order(:id).pluck(:id, :code, :note, :created_at, :updated_at)
      table = model.assigned_table_name
      connection = Organizations::Model.connection
      other_indexes = connection.indexes(table).reject { |index| index.columns == [ "code" ] }.map(&:name).sort

      assert code.reload.update(required: false, unique: false)
      assert model.reload.unpublished_changes?
      publication = Organizations::Model::Publication.new(model)
      assert_equal [ "Make Code optional", "Remove uniqueness from Code" ], publication.operations.map(&:description)
      assert publication.valid?

      klass = Organizations::Model::Entry.for(model)
      assert_not klass.new(code: nil).valid?, "the contract only changes after Publish"
      assert klass.new(code: "A").tap(&:valid?).errors.of_kind?(:code, :taken)
      assert_not connection.columns(table).find { |column| column.name == "code" }.null
      assert connection.indexes(table).any? { |index| index.unique && index.columns == [ "code" ] }

      publish(model)
      assert connection.columns(table).find { |column| column.name == "code" }.null
      assert connection.indexes(table).none? { |index| index.columns == [ "code" ] }
      assert_equal other_indexes, connection.indexes(table).map(&:name).sort
      assert_not model.unpublished_changes?
      assert_not code.reload.shape_pending?
      assert_not code.applied_required?

      klass = Organizations::Model::Entry.for(model)
      assert_equal before, klass.order(:id).pluck(:id, :code, :note, :created_at, :updated_at).first(2)
      assert klass.create!(code: nil)
      assert klass.create!(code: "A")
    end
  end

  test "one-to-one to many-to-one drops only the unique index of the foreign key" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      company = project.models.create!(name: "Company", identifier: "companies")
      publish(company)
      model = project.models.create!(name: "Customer", identifier: "customers", owned: true)
      relation = model.model_attributes.create!(name: "Company", identifier: "company", kind: "relation", cardinality: "one_to_one", related_model: company)
      model.model_attributes.create!(name: "Code", identifier: "code", kind: "text", unique: true)
      publish(model)
      table = model.assigned_table_name
      connection = Organizations::Model.connection
      kept = connection.indexes(table).reject { |index| index.columns == [ "company_id" ] }.map(&:name).sort
      assert connection.indexes(table).any? { |index| index.unique && index.columns == [ "company_id" ] }

      assert relation.reload.update(cardinality: "n_to_one")
      assert_equal [ "Remove uniqueness from Company" ], Organizations::Model::Publication.new(model.reload).operations.map(&:description)
      publish(model)

      assert connection.column_exists?(table, "company_id")
      assert connection.indexes(table).none? { |index| index.columns == [ "company_id" ] }
      assert_equal kept, connection.indexes(table).map(&:name).sort
      assert relation.reload.applied_unique? == false
      klass = Organizations::Model::Entry.for(model)
      assert klass.create!(company_id: company_row(company), code: "A")
      assert klass.create!(company_id: company_row(company), code: "B")
    end
  end

  test "a failed relaxation rolls back the ones before it" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      code = model.model_attributes.create!(name: "Code", identifier: "code", kind: "text", required: true, unique: true)
      note = model.model_attributes.create!(name: "Note", identifier: "note", kind: "text", required: true)
      publish(model)
      code.reload.update!(required: false)
      note.reload.update!(required: false)
      assert model.reload.publish_later

      klass = Organizations::Model::Publication::DropNotNull
      original = klass.instance_method(:apply!)
      calls = 0
      klass.define_method(:apply!) do
        calls += 1
        original.bind_call(self)
        raise "forced failure" if calls == 2
      end
      begin
        assert_not model.apply_publication!
      ensure
        klass.define_method(:apply!, original)
      end

      columns = Organizations::Model.connection.columns(model.assigned_table_name).index_by(&:name)
      assert_not columns["code"].null
      assert_not columns["note"].null
      assert code.reload.applied_required?
      assert model.reload.publication_error?
    end
  end

  test "the published event lists the applied operations in order, with identifiers and no values" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      title = model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      code = model.model_attributes.create!(name: "Code", identifier: "code", kind: "text", required: true, unique: true)
      year = model.model_attributes.create!(name: "Year", identifier: "year", kind: "integer")
      note = model.model_attributes.create!(name: "Note", identifier: "note", kind: "text")
      old_key = model.unique_keys.create!(attribute_ids: [ title.id, year.id ])
      publish(model)
      assert_equal [ "create_table", "create_unique_key" ], published_operations.map { |item| item["type"] }
      Organizations::Model::Entry.for(model).create!(title: "A", code: "X", year: 2020, note: nil)

      assert old_key.reload.remove
      model.model_attributes.create!(name: "Amount", identifier: "amount", kind: "integer")
      assert code.reload.update(required: false, unique: false)
      note.reload.update!(required: true, backfill_value: "secret-fill")
      model.unique_keys.create!(attribute_ids: [ title.id, note.id ])
      publish(model.reload)

      assert_equal [
        { "type" => "drop_unique_key", "attributes" => [ "title", "year" ], "name" => "Title + Year" },
        { "type" => "add_column", "attribute" => "amount", "name" => "Amount" },
        { "type" => "drop_not_null", "attribute" => "code", "name" => "Code" },
        { "type" => "drop_unique_index", "attribute" => "code", "name" => "Code" },
        { "type" => "require_attribute", "attribute" => "note", "name" => "Note", "backfill" => true },
        { "type" => "create_unique_key", "attributes" => [ "title", "note" ], "name" => "Title + Note" }
      ], published_operations
      event = Organizations::AuditEvent.where(action: "model.published").order(:id).last
      assert_not_includes event.attributes.to_json, "secret-fill"
      assert_equal "secret-fill", Organizations::Model::Entry.for(model).sole.note
    end
  end

  test "require_attribute records backfill only when empty rows were actually filled" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      note = model.model_attributes.create!(name: "Note", identifier: "note", kind: "text")
      publish(model)
      note.reload.update!(required: true, backfill_value: "fill")
      publish(model.reload)
      assert_equal [ { "type" => "require_attribute", "attribute" => "note", "name" => "Note", "backfill" => false } ], published_operations

      other = model.model_attributes.create!(name: "Other", identifier: "other", kind: "text")
      publish(model.reload)
      Organizations::Model::Entry.for(model).create!(note: "x", other: nil)
      other.reload.update!(required: true, backfill_value: "fill")
      publish(model.reload)
      assert_equal true, published_operations.last["backfill"]
    end
  end

  private
  def published_operations
    Organizations::AuditEvent.where(action: "model.published").order(:id).last.metadata["operations"]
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

  def company_row(company)
    Organizations::Model::Entry.for(company.reload).create!.id
  end

  def project
    Organizations::Project.order(:id).first
  end

  def publish(model)
    assert model.publish_later
    model.apply_publication!
    model.reload
    assert model.publication_published?
  end

  def failing_on_call(number)
    calls = 0
    klass = Organizations::Model::Publication::AddColumn
    original = klass.instance_method(:apply!)
    klass.define_method(:apply!) do
      calls += 1
      raise "forced failure" if calls == number

      original.bind_call(self)
    end
    yield
  ensure
    klass.define_method(:apply!, original)
  end

  def assert_nullability_change_kept_integrity(table, nullable:)
    connection = Organizations::Model.connection
    assert_equal nullable, connection.columns(table).find { |column| column.name == "notes" }.null
    assert connection.indexes(table).any? { |index| index.unique && index.columns == [ "code" ] }, "unique index on code"
    assert connection.indexes(table).any? { |index| index.columns == [ "owned_by_id" ] }, "index on owned_by_id"
    assert_equal [ "organizations_users" ], connection.foreign_keys(table).map(&:to_table)
    assert_empty connection.select_rows("PRAGMA foreign_key_check")
    assert_equal 1, connection.select_value("PRAGMA foreign_keys")
  end
end
