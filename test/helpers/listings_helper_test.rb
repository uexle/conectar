require "test_helper"

class ListingsHelperTest < ActionView::TestCase
  test "listing icons exist as phosphor regular files" do
    %w[ magnifying-glass funnel plus eye pencil-simple trash dots-three-vertical ].each do |name|
      path = Rails.root.join("app/assets/svg/icons/phosphor/regular/#{name}.svg")
      assert path.file?, "#{name} is missing at #{path}"
    end
  end

  test "page and toolbar button classes stay neutral without btn-outline" do
    disabled = listings_page_button_class(disabled: true)
    assert_includes disabled, "bg-base-100"
    assert_not_includes disabled, "btn-disabled"

    idle = listings_control_button_class(active: false, square: true)
    assert_includes idle, "bg-base-200"
    assert_not_includes idle, "btn-outline"

    action = listings_row_action_class
    assert_includes action, "bg-base-200"
    assert_not_includes action, "btn-outline"

    row = listings_row_class
    assert_includes row, "bg-base-100"
    assert_includes row, "color-mix"
    assert_not_includes row, "group"
    assert_includes listings_row_class(clickable: true), "cursor-pointer"
  end

  test "listings_path_with uses the index path from a member or create request" do
    {
      "update" => "3",
      "create" => nil,
      "index" => nil
    }.each do |action, id|
      request.path_parameters.replace(
        { controller: "tenant_records", action:, project_identifier: "abcdefghijkl", model_identifier: "notes" }.tap do |parameters|
          parameters[:id] = id if id
        end
      )

      href = listings_path_with(dir: "desc")

      assert_includes href, "dir=desc", action
      assert_match %r{/abcdefghijkl/notes\?}, href
      assert_no_match %r{/notes/3}, href
    end
  end

  test "listings_path_with uses the users index from a member request" do
    request.path_parameters.replace(controller: "tenant_users", action: "update", id: "9")

    href = listings_path_with(sort: "email")

    assert_includes href, "sort=email"
    assert_match %r{/users\?}, href
    assert_no_match %r{/users/9}, href
  end
end
