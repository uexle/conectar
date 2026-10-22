require "test_helper"

class Organizations::ModelAttribute::EnumerationTest < ActiveSupport::TestCase
  include ModelAttributeTestHelper

  self.use_transactional_tests = false

  teardown { destroy_tenant "modelorg" }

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
end
