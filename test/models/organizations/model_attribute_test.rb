require "test_helper"

class Organizations::ModelAttributeTest < ActiveSupport::TestCase
  include ModelAttributeTestHelper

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

  test "keeping values in history is off by default, only for value kinds, and is metadata with no publication" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      other = project.models.create!(name: "Region", identifier: "regions")
      kinds = %w[ text integer decimal boolean date datetime enumeration ].map do |kind|
        model.model_attributes.create!(name: "Field #{kind}", kind:, enum_values: (%w[ a b ] if kind == "enumeration"), history_values: true)
      end
      file = model.model_attributes.create!(name: "Photo", kind: "file", history_values: true)
      relation = model.model_attributes.create!(name: "Region", kind: "relation", cardinality: "n_to_one", related_model: other, history_values: true)
      plain = model.model_attributes.create!(name: "Plain", kind: "text")

      assert(kinds.all?(&:history_values?))
      assert_not file.history_values?
      assert_not relation.history_values?
      assert_not plain.history_values?

      assert model.publish_later
      model.apply_publication!
      assert plain.reload.update(history_values: true)
      assert_not model.reload.unpublished_changes?
      assert_not plain.shape_pending?
      assert Organizations::Model::Entry.for(model).catalog_rule_for("plain")[:history_values]
    end
  end
end
