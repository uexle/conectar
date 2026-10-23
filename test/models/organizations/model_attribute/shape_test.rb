require "test_helper"

class Organizations::ModelAttribute::ShapeTest < ActiveSupport::TestCase
  include ModelAttributeTestHelper

  self.use_transactional_tests = false

  teardown { destroy_tenant "modelorg" }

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
end
