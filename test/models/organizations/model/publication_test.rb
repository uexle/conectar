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
      assert_not connection.column_exists?(table, "photo")
      assert connection.indexes(table).any? { |index| index.unique && index.columns == [ "company_id" ] }
      assert_equal table, model.physical_table_name
      assert model.model_attributes.where(applied_at: nil).none?
    end
  end

  test "adds an optional column later and refuses a required column on a live table" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      publish(model)

      notes = model.model_attributes.create!(name: "Notes", identifier: "notes", kind: "text")
      publish(model.reload)
      assert Organizations::Model.connection.column_exists?(model.assigned_table_name, "notes")
      assert notes.reload.applied_at

      extra = model.model_attributes.create!(name: "Code", identifier: "code", kind: "text")
      extra.update_columns(required: true)
      publication = Organizations::Model::Publication.new(model.reload)
      assert_not publication.valid?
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
    end
  end

  test "publishing a many-to-many relation materializes the junction table" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors = project.models.create!(name: "Doctor", identifier: "doctors")
      patients = project.models.create!(name: "Patient", identifier: "patients")
      relation = doctors.model_attributes.create!(
        name: "Patients",
        kind: "relation",
        cardinality: "n_to_n",
        related_model: patients,
        unique: true,
        junction_name: "Consulta"
      )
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
      junction.junction_endpoints.each { |attribute| assert connection.column_exists?(junction_table, attribute.column_name) }
      assert connection.indexes(junction_table).any? { |index| index.unique && index.columns.size == 2 }
      assert junction.publication_published?
      assert relation.reload.applied_at
    end
  end

  test "a many-to-many pair is not unique unless asked" do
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
      doctors.model_attributes.create!(name: "Patients", kind: "relation", cardinality: "n_to_n", related_model: patients, junction_name: "Consulta")

      descriptions = Organizations::Model::Publication.new(doctors.reload).operations.map(&:description)

      assert_equal [ "Create the table with 0 fields", "Create the table of the relation Consulta" ], descriptions
    end
  end

  test "the preflight reports what blocks with a count and a sample" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      publish(model)
      %w[ Code Region ].each { |name| model.model_attributes.create!(name:, kind: "text").update_columns(required: true) }
      publication = Organizations::Model::Publication.new(model.reload)

      assert_not publication.valid?
      assert_equal [ { code: :required_after_publish, count: 2, sample: %w[ Code Region ] } ], publication.blocks
      assert_equal "2 fields must be optional (Code and Region): a field added after publishing cannot be required.", publication.error_message
    end
  end

  test "the job runs the preflight again and does not trust the request" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      publish(model)
      notes = model.model_attributes.create!(name: "Notes", identifier: "notes", kind: "text")
      assert model.publish_later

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
