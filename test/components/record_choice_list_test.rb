require "test_helper"

class RecordChoiceListTest < ViewComponent::TestCase
  test "links an inverse relation outside the turbo frame" do
    render_inline(RecordChoiceList.new(
      choices: [ { label: "Acme", path: "/project/customers/1" } ], project: nil, target: nil
    ))

    assert_selector "a[href='/project/customers/1'][data-turbo-frame='_top']", text: "Acme"
  end

  test "shows the existing empty message" do
    render_inline(RecordChoiceList.new(choices: [], project: nil, target: nil))

    assert_text I18n.t("tenant_records.choice_none")
    assert_no_selector "a"
  end
end
