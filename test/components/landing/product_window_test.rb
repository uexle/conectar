require "test_helper"

class Landing::ProductWindowTest < ViewComponent::TestCase
  test "the API response uses the same featured order as the grid" do
    order = Landing::OrderGrid::FEATURED_ORDER
    render_inline(Landing::ProductWindow.new(state: :connect))

    assert_text "GET /api/projects/loja/pedidos/#{order.id}"
    record = JSON.parse(page.find("pre").text)["data"]
    assert_equal [ order.id, order.customer_id, order.status, order.total ],
                 record.values_at("id", "cliente_id", "status", "total")
  end

  test "all approved states render" do
    Landing::ProductWindow::STATES.each do |state|
      render_inline(Landing::ProductWindow.new(state:))
      assert_text "lojaaurora.conectar.app"
    end
  end
end
