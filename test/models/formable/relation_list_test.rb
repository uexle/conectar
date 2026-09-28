require "test_helper"

class Formable::RelationListTest < ActiveSupport::TestCase
  test "marks selected ids and coerces hash items" do
    list = Formable::RelationList.new(
      title: "Members",
      items: [ { id: 1, label: "Ada" }, { id: 2, label: "Grace", path: "/x" } ],
      param: "member_ids[]",
      selected_ids: [ 2 ],
      searchable: true,
      editable: true
    )

    assert list.searchable?
    assert list.editable?
    assert_not list.selected?(1)
    assert list.selected?(2)
    assert_equal "Grace", list.items.last.label
    assert_equal "/x", list.items.last.path
  end
end
