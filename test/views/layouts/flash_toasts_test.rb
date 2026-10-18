require "test_helper"

class FlashToastsTest < ActionView::TestCase
  test "renders notice alert and warning toasts" do
    flash[:notice] = "Created"
    flash[:alert] = [ "Name is invalid", "Email is taken" ]
    flash[:warning] = "Heads up"

    render partial: "layouts/flash_toasts"

    assert_select "[data-flash=notice].alert-success", text: /Created/
    assert_select "[data-flash=alert].alert-error", count: 2
    assert_select "[data-flash=warning].alert-warning", text: /Heads up/
    assert_select "[data-controller=toast]", count: 4
  end
end
