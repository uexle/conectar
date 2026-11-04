require "test_helper"

class Settings::SectionTest < ActiveSupport::TestCase
  setup do
    @sections = Platform::Setting.sections
    Platform::Setting.section(:branding) do
      string :footer, default: "conectar"
      enum :tone, values: %w[ calm bright ], default: "calm"
      integer :columns, default: 2

      validate_section { errors.add(:base, :invalid) if tone == "bright" && columns > 3 }
    end
  end

  teardown { Platform::Setting.sections = @sections }

  test "casts what the form sends to the declared type" do
    section = Platform::Setting[:branding]
    section.assign_attributes(columns: "4", footer: :hello)

    assert_equal 4, section.columns
    assert_equal "hello", section.footer
  end

  test "refuses a value outside the enum, an empty value and the section rule" do
    section = Platform::Setting[:branding]

    assert_not section.update(tone: "loud", columns: "")
    assert section.errors.added?(:tone, :inclusion)
    assert section.errors.added?(:columns, :blank)

    assert_not Platform::Setting[:branding].update(tone: "bright", columns: 4)
    assert_empty Platform::Setting.all
  end

  test "is a form for the section card" do
    section = Platform::Setting[:branding]

    assert section.persisted?
    assert_equal "Platform::Setting::Branding", section.model_name.name
    assert_equal :"platform/setting/branding", section.model_name.i18n_key
    assert_equal %w[ footer tone columns ], section.definitions.keys
  end
end
