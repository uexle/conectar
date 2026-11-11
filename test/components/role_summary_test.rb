require "test_helper"

class RoleSummaryTest < ViewComponent::TestCase
  Block = Authorization::AccessSummary::Block
  Summary = Struct.new(:blocks)

  def summary(*blocks) = Summary.new(blocks.map { |reach, label, sentences| Block.new(reach:, label:, sentences:, via: [], hidden: 0) })

  test "one paragraph in the frame: the environment as it is, each project after its name, every sentence closed" do
    render_inline RoleSummary.new(summary: summary([ "*", "Acme", [ "Sees people in the same group" ] ], [ "clinic", "Clinic", [ "Sees everything." ] ]), outside: [ "Store" ])

    assert_selector "turbo-frame#role_summary[data-permission-matrix-target=summary]",
      text: "Sees people in the same group. Clinic: Sees everything. No access in Store."
    assert_no_selector "mark"
  end

  test "what the saved role does not say stands out, what it says does not" do
    saved = summary([ "*", "Acme", [ "Sees people in the same group." ] ])
    draft = summary([ "*", "Acme", [ "Sees people in the same group." ] ], [ "clinic", "Clinic", [ "Sees everything." ] ])
    render_inline RoleSummary.new(summary: draft, saved:, outside: [], saved_outside: [ "Clinic" ])

    assert_selector "mark.text-ui-accent", count: 1, text: "Clinic: Sees everything."
  end

  test "nothing allowed says so" do
    render_inline RoleSummary.new(summary: summary)
    assert_selector "turbo-frame#role_summary", text: "No permissions yet."
  end
end
