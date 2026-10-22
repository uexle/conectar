require "test_helper"

class Organizations::ModelAttribute::JunctionTest < ActiveSupport::TestCase
  include ModelAttributeTestHelper

  self.use_transactional_tests = false

  teardown { destroy_tenant "modelorg" }

  test "creating a many-to-many builds the junction, both ends and the inverse in one go" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors = project.models.create!(name: "Doctor", identifier: "doctors")
      patients = project.models.create!(name: "Patient", identifier: "patients")
      version = patients.reload.catalog_version
      relation = doctors.model_attributes.new(name: "Patients", kind: "relation", cardinality: "n_to_n", related_model: patients)

      assert_difference -> { Organizations::Model.where(junction: true).count } => 1,
                        -> { patients.model_attributes.where(cardinality: "n_to_n").count } => 1 do
        assert relation.save_with_junction
      end

      junction = relation.junction_model
      inverse = patients.model_attributes.find_by!(cardinality: "n_to_n")
      assert relation.persisted?
      assert junction.junction?
      assert_equal "Doctor Patient", junction.name
      assert_equal [ doctors.id, patients.id ], junction.junction_endpoints.map(&:related_model_id)
      assert junction.junction_endpoints.all?(&:required?)
      assert_equal junction.id, relation.reload.junction_model_id
      assert_equal junction.id, inverse.junction_model_id
      assert_operator patients.reload.catalog_version, :>, version
    end
  end

  test "an invalid many-to-many returns false with its error and leaves nothing behind" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors = project.models.create!(name: "Doctor", identifier: "doctors")
      patients = project.models.create!(name: "Patient", identifier: "patients")
      assert doctors.model_attributes.new(name: "Patients", kind: "relation", cardinality: "n_to_n", related_model: patients).save_with_junction
      existing = Organizations::Model.find_by!(junction: true)
      foreign = Organizations::Project.create!(name: "Other").models.create!(name: "Invoice", identifier: "invoices")
      invalid = {
        different_project: doctors.model_attributes.new(name: "Invoices", kind: "relation", cardinality: "n_to_n", related_model: foreign),
        junction: doctors.model_attributes.new(name: "Visits", kind: "relation", cardinality: "n_to_n", related_model: existing)
      }

      invalid.each do |error, relation|
        assert_no_difference -> { Organizations::Model.count }, -> { Organizations::ModelAttribute.count } do
          assert_not relation.save_with_junction
        end
        assert relation.errors.of_kind?(:related_model, error), error.inspect
        assert relation.new_record?
        assert_nil relation.junction_model
      end
    end
  end

  test "a failure after the first write undoes the attribute, the junction and its ends" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors = project.models.create!(name: "Doctor", identifier: "doctors")
      patients = project.models.create!(name: "Patient", identifier: "patients")
      relation = doctors.model_attributes.new(name: "Patients", kind: "relation", cardinality: "n_to_n", related_model: patients)
      relation.define_singleton_method(:create_inverse) { raise ActiveRecord::RecordInvalid, self }

      assert_no_difference -> { Organizations::Model.count }, -> { Organizations::ModelAttribute.count } do
        assert_not relation.save_with_junction
      end
      assert relation.new_record?
      assert_nil relation.junction_model
    end
  end

  test "a many-to-many saved without the explicit action is refused and builds no junction" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors = project.models.create!(name: "Doctor", identifier: "doctors")
      patients = project.models.create!(name: "Patient", identifier: "patients")

      relation = nil
      assert_no_difference -> { Organizations::Model.count }, -> { Organizations::ModelAttribute.count } do
        relation = doctors.model_attributes.create(name: "Patients", kind: "relation", cardinality: "n_to_n", related_model: patients)
      end
      assert_not relation.persisted?
      assert relation.errors.of_kind?(:junction_model, :blank)
    end
  end

  test "saving a many-to-many again does not build a second junction" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors = project.models.create!(name: "Doctor", identifier: "doctors")
      patients = project.models.create!(name: "Patient", identifier: "patients")
      relation = doctors.model_attributes.new(name: "Patients", kind: "relation", cardinality: "n_to_n", related_model: patients)
      assert relation.save_with_junction

      assert_no_difference -> { Organizations::Model.where(junction: true).count },
                           -> { patients.model_attributes.where(cardinality: "n_to_n").count } do
        assert relation.save_with_junction
        assert relation.update(name: "Clients")
        assert Organizations::ModelAttribute.find(relation.id).save
      end
    end
  end

  test "provisions a named junction with an inverse" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors = project.models.create!(name: "Doctor", identifier: "doctors")
      patients = project.models.create!(name: "Patient", identifier: "patients")
      relation = doctors.model_attributes.new(
        name: "Patients",
        kind: "relation",
        cardinality: "n_to_n",
        related_model: patients,
        required: true,
        junction_name: "Consulta"
      )
      assert relation.save_with_junction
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
      relation = doctors.model_attributes.new(
        name: "Patients",
        kind: "relation",
        cardinality: "n_to_n",
        related_model: patients
      )
      assert relation.save_with_junction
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
      relation = doctors.model_attributes.new(
        name: "Patients",
        kind: "relation",
        cardinality: "n_to_n",
        related_model: patients
      )
      assert relation.save_with_junction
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
      relation = doctors.model_attributes.new(
        name: "Peers",
        kind: "relation",
        cardinality: "n_to_n",
        related_model: doctors
      )
      assert relation.save_with_junction
      junction = Organizations::Model.find(relation.junction_model_id)
      endpoints = junction.junction_endpoints

      assert_equal 2, endpoints.size
      assert_equal 1, doctors.model_attributes.where(cardinality: "n_to_n").count
      assert_not endpoints.first.destroy
      assert endpoints.first.errors.of_kind?(:base, :junction_endpoint)
    end
  end

  test "the ends of an auxiliary relation stay required" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors = project.models.create!(name: "Doctor", identifier: "doctors")
      patients = project.models.create!(name: "Patient", identifier: "patients")
      relation = doctors.model_attributes.new(name: "Patients", identifier: "patients", kind: "relation", cardinality: "n_to_n", related_model: patients)
      assert relation.save_with_junction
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

  test "a draft many-to-many refuses leaving many-to-many and keeps its junction" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors, patients, relation = draft_many_to_many
      junction_id = relation.junction_model_id

      assert_no_difference -> { Organizations::Model.where(junction: true).count },
                           -> { patients.model_attributes.where(cardinality: "n_to_n").count } do
        assert_not relation.update(cardinality: "n_to_one")
      end
      assert relation.errors.of_kind?(:cardinality, :n_to_n_fixed)
      relation.reload
      assert_equal "n_to_n", relation.cardinality
      assert_equal junction_id, relation.junction_model_id
      assert_equal doctors.id, relation.model_id
    end
  end

  test "a draft many-to-many refuses another target and gives it no inverse" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      _doctors, patients, relation = draft_many_to_many
      nurses = project.models.create!(name: "Nurse", identifier: "nurses")

      assert_no_difference -> { nurses.model_attributes.count } do
        assert_not relation.update(related_model: nurses)
      end
      assert relation.errors.of_kind?(:related_model, :n_to_n_fixed)
      assert_equal patients.id, relation.reload.related_model_id
    end
  end

  test "a draft many-to-many refuses another kind and stays a many-to-many" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      _doctors, _patients, relation = draft_many_to_many
      junction_id = relation.junction_model_id

      assert_not relation.update(kind: "text")
      assert relation.errors.of_kind?(:cardinality, :n_to_n_fixed)
      relation.reload
      assert relation.n_to_n?
      assert_equal junction_id, relation.junction_model_id
      assert Organizations::Model.exists?(junction_id)
    end
  end

  test "a draft many-to-one refuses becoming a many-to-many without a junction" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors = project.models.create!(name: "Doctor", identifier: "doctors")
      patients = project.models.create!(name: "Patient", identifier: "patients")
      relation = doctors.model_attributes.create!(name: "Patient", kind: "relation", cardinality: "n_to_one", related_model: patients)

      assert_no_difference -> { Organizations::Model.where(junction: true).count } do
        assert_not relation.update(cardinality: "n_to_n")
      end
      assert relation.errors.of_kind?(:cardinality, :n_to_n_fixed)
      assert_equal "n_to_one", relation.reload.cardinality
      assert_nil relation.junction_model_id
    end
  end

  test "edits that keep the shape still save on draft relations" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors, patients, relation = draft_many_to_many
      nurses = project.models.create!(name: "Nurse", identifier: "nurses")
      many_to_one = doctors.model_attributes.create!(name: "Patient", kind: "relation", cardinality: "n_to_one", related_model: patients)

      assert relation.update(name: "Clients")
      assert relation.update(unique: true)
      assert relation.reload.unique?
      assert many_to_one.update(cardinality: "one_to_one")
      assert many_to_one.update(related_model: nurses)
      assert_equal [ "one_to_one", nurses.id ], [ many_to_one.reload.cardinality, many_to_one.related_model_id ]
    end
  end

  private
  def draft_many_to_many
    doctors = project.models.create!(name: "Doctor", identifier: "doctors")
    patients = project.models.create!(name: "Patient", identifier: "patients")
    relation = doctors.model_attributes.new(name: "Patients", kind: "relation", cardinality: "n_to_n", related_model: patients)
    assert relation.save_with_junction
    [ doctors, patients, relation ]
  end
end
