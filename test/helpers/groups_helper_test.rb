require "test_helper"

class GroupsHelperTest < ActionView::TestCase
  test "carries the list's search as hidden fields" do
    html = groups_query_fields(q: "ops")

    assert_includes html, %(name="q" value="ops")
  end
end
