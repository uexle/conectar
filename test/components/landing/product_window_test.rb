require "test_helper"

class Landing::ProductWindowTest < ViewComponent::TestCase
  test "the API response uses the same featured order as the grid" do
    order = Landing::OrderGrid::INITIAL_ORDER
    render_inline(Landing::ProductWindow.new(state: :connect, framed: false))

    assert_text "/api/projects/loja/pedidos/#{order.id}"
    record = JSON.parse(page.find("pre").text)["data"]
    assert_equal [ order.id, order.customer_id, order.status, order.total ],
                 record.values_at("id", "cliente_id", "status", "total")
  end

  test "each window renders its own product state" do
    examples = {
      grid: "nf-1042.pdf", model: "Publish changes", publish: "Published",
      fill: "Padaria Bom Dia", connect: "200 OK", track: "Ana Lima edited 1 field"
    }

    examples.each do |state, text|
      render_inline(Landing::ProductWindow.new(state:))
      assert_text "lojaaurora.conectar.app"
      assert_text text
      if state == :connect
        assert_selector "[data-landing-terminal]", text: "Terminal"
        assert_no_selector "[data-landing-browser-bar], [data-landing-mode]"
        assert_no_text "Python"
      else
        assert_selector "[data-landing-browser-bar]"
      end
    end
  end
end
