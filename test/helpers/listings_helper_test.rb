require "test_helper"

class ListingsHelperTest < ActionView::TestCase
  test "listing icons exist as phosphor regular files" do
    %w[ magnifying-glass funnel plus eye pencil-simple trash ].each do |name|
      path = Rails.root.join("app/assets/svg/icons/phosphor/regular/#{name}.svg")
      assert path.file?, "#{name} is missing at #{path}"
    end
  end

  test "page and toolbar button classes stay neutral without btn-outline" do
    disabled = listings_page_button_class(disabled: true)
    assert_includes disabled, "bg-base-100"
    assert_not_includes disabled, "btn-disabled"

    idle = listings_control_button_class(active: false, square: true)
    assert_includes idle, "bg-base-200"
    assert_not_includes idle, "btn-outline"

    action = listings_row_action_class
    assert_includes action, "bg-base-200"
    assert_not_includes action, "btn-outline"
  end
end
