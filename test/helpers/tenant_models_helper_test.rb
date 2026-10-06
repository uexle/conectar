require "test_helper"

class TenantModelsHelperTest < ActionView::TestCase
  test "kind options cover the catalog" do
    labels = schema_kind_options.map(&:last)

    assert_equal Organizations::ModelAttribute::KINDS, labels
  end

  test "editor status is a single unpublished label when published with pending changes" do
    model = Organizations::Model.new(publication_status: "published", published_at: Time.current)
    model.define_singleton_method(:unpublished_changes?) { true }

    assert_equal "unpublished", schema_editor_status(model)
  end
end
