require "test_helper"

class FlashToastsTest < ActionView::TestCase
  test "renders notice, alert and warning as neutral toasts with their tone and role" do
    flash[:notice] = "Created"
    flash[:alert] = [ "Name is invalid", "Email is taken" ]
    flash[:warning] = "Heads up"

    render partial: "layouts/flash_toasts"

    assert_select "[data-flash=notice][role=status]", text: /Created/ do
      assert_select "svg.text-ui-success"
    end
    assert_select "[data-flash=alert][role=alert]", count: 2 do
      assert_select "svg.text-ui-danger", count: 2
    end
    assert_select "[data-flash=warning][role=status]", text: /Heads up/ do
      assert_select "svg.text-ui-warning"
    end
    assert_select "[data-controller=ui--toast][data-ui--toast-duration-value=5000]", count: 4
    assert_select "[data-action*='ui--toast#dismiss']", count: 4
  end

  test "the undo toast keeps its action" do
    flash[:undo] = { "message" => "Deleted", "href" => "/undo" }

    render partial: "layouts/flash_toasts"

    assert_select "[data-flash=undo] form[action='/undo'] button", text: "Undo"
  end
end
