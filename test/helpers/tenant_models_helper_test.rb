require "test_helper"

class TenantModelsHelperTest < ActionView::TestCase
  test "kind options cover the catalog" do
    labels = schema_kind_options.map(&:last)

    assert_equal Organizations::ModelAttribute::KINDS, labels
  end
end
