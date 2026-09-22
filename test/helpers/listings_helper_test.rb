require "test_helper"

class ListingsHelperTest < ActionView::TestCase
  test "listing icons exist as phosphor regular files" do
    %w[ magnifying-glass funnel arrows-down-up arrow-up arrow-down arrow-counter-clockwise plus eye pencil-simple trash x ].each do |name|
      path = Rails.root.join("app/assets/svg/icons/phosphor/regular/#{name}.svg")
      assert path.file?, "#{name} is missing at #{path}"
    end
  end

  test "disabled pagination buttons keep an idle fill instead of btn-disabled" do
    disabled = listings_page_button_class(disabled: true)
    assert_includes disabled, "bg-base-100"
    assert_includes disabled, "border-base-content/20"
    assert_not_includes disabled, "btn-outline"
    assert_not_includes disabled, "btn-disabled"
    assert_includes listings_page_button_class(current: true), "bg-base-content"
    assert_includes listings_page_button_class, "max-h-8"
    assert_includes listings_page_button_class, "overflow-hidden"
  end

  test "idle toolbar buttons match the search field fill and border" do
    idle = listings_control_button_class(active: false, square: true)
    assert_includes idle, "bg-base-200"
    assert_includes idle, "border-base-content/20"
    assert_includes idle, "hover:border-base-content/20"
    assert_includes idle, "shadow-none"
    assert_not_includes idle, "btn-outline"
    assert_includes listings_control_button_class(active: true, square: false), "bg-base-content"
  end

  test "row actions use a light Paper-2 fill with contrast on the row" do
    action = listings_row_action_class
    assert_includes action, "bg-base-200"
    assert_includes action, "border-base-content/20"
    assert_includes action, "text-base-content/40"
    assert_includes action, "hover:border-base-content/20"
    assert_includes action, "hover:bg-base-content"
    assert_includes action, "hover:text-base-100"
    assert_not_includes action, "btn-outline"
    assert_not_includes action, "bg-transparent"
    assert_not_includes action, "bg-base-content/10"
  end
end
