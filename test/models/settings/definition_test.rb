require "test_helper"

class Settings::DefinitionTest < ActiveSupport::TestCase
  test "names the row key after the section and checks a value against its type" do
    definition = Organizations::Setting.definition("access.jwt_enabled")

    assert_equal "access.jwt_enabled", definition.key
    assert_equal true, definition.default
    assert_equal "JWT", definition.label
    assert_equal false, definition.cast("0")
    assert definition.valid?(false)
    assert_not definition.valid?(nil)
    assert_not definition.valid?("false")
  end

  test "an enum accepts only its values" do
    section = Class.new(Settings::Section) { self.section_name = "look" }
    definition = Settings::Definition.new(section:, name: :tone, type: :string, default: "calm", values: %w[ calm bright ])

    assert definition.valid?("bright")
    assert_not definition.valid?("loud")
  end
end
