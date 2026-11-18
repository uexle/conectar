require "test_helper"

class Ui::GuideHeaderTest < ViewComponent::TestCase
  include ComponentTestHelper

  test "renders the kicker with the brand dot, one h1, the lede and the [+] note" do
    render_inline(Ui::GuideHeader.new(kicker: "Começo · Envelope", title: "Envelope", lede: "Toda resposta…", note: "Exemplo fictício."))

    assert_selector "header p span.bg-ui-brand.size-2[aria-hidden=true]"
    assert_selector "header p", text: "Começo · Envelope"
    assert_selector "h1", count: 1, text: "Envelope"
    assert_selector "p", text: "Toda resposta…"
    assert_selector "p.font-ui-mono", text: "[+] Exemplo fictício."
  end

  test "only the title is required" do
    render_inline(Ui::GuideHeader.new(kicker: nil, title: "Erros"))

    assert_selector "header > *", count: 1
    assert_raises(ArgumentError) { Ui::GuideHeader.new(kicker: "k", title: "") }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::GuideHeaderPreview
  end
end
