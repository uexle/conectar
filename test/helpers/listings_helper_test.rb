require "test_helper"

class ListingsHelperTest < ActionView::TestCase
  test "query_fields carries a query through a form, with arrays and nested hashes" do
    html = query_fields(section: "groups", q: "ada", group: [ "1", "2" ], f: { status: "open" })

    assert_includes html, %(name="section" value="groups")
    assert_includes html, %(name="q" value="ada")
    assert_equal 2, html.scan(%(name="group[]")).size
    assert_includes html, %(name="f[status]" value="open")
  end

  test "listings_path_with uses the index path from a member or create request" do
    {
      "update" => "3",
      "create" => nil,
      "index" => nil
    }.each do |action, id|
      request.path_parameters.replace(
        { controller: "tenant/records", action:, project_identifier: "abcdefghijkl", model_identifier: "notes" }.tap do |parameters|
          parameters[:id] = id if id
        end
      )

      href = listings_path_with(dir: "desc")

      assert_includes href, "dir=desc", action
      assert_match %r{/abcdefghijkl/notes\?}, href
      assert_no_match %r{/notes/3}, href
    end
  end

  test "listings_path_with uses the groups index from a member request" do
    request.path_parameters.replace(controller: "tenant/groups", action: "update", id: "9")

    href = listings_path_with(sort: "name")

    assert_includes href, "sort=name"
    assert_match %r{/groups\?}, href
    assert_no_match %r{/groups/9}, href
  end
end
