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
end
