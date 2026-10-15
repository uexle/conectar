require "test_helper"

class TenantModelsHelperTest < ActionView::TestCase
  test "kind options cover the catalog" do
    labels = schema_kind_options.map(&:last)

    assert_equal Organizations::ModelAttribute::KINDS, labels
  end

  test "schema_enum_radio_class maps catalog tones" do
    assert_nil schema_enum_radio_class("ghost")
    assert_equal "radio-primary", schema_enum_radio_class("primary")
    assert_equal "radio-neutral", schema_enum_radio_class("neutral")
  end

  test "schema_enum_entries starts with a blank row" do
    attribute = Organizations::ModelAttribute.new(kind: "enumeration")

    assert_equal [ { "value" => "", "color" => "ghost" } ], schema_enum_entries(attribute)
  end

  test "editor status is a single unpublished label when published with pending changes" do
    model = Organizations::Model.new(publication_status: "published", published_at: Time.current)
    model.define_singleton_method(:unpublished_changes?) { true }

    assert_equal "unpublished", schema_editor_status(model)
  end
end
