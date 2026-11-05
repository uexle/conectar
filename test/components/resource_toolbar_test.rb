require "test_helper"

class ResourceToolbarTest < ViewComponent::TestCase
  FILTERS = ResourceToolbarPreview::FILTERS

  test "without a count the band has no X of Y" do
    render_inline(ResourceToolbar.new(path: "/users", query: {}, search_label: "Search"))

    assert_selector "form[role=search]"
    assert_no_selector "p[aria-live=polite]"
  end

  test "a tally is the count text without changing N of M" do
    render_inline(ResourceToolbar.new(path: "/groups", query: {}, search_label: "Search groups", tally: "3 groups"))

    assert_selector "p[aria-live=polite]", text: "3 groups"
    assert_no_text "of"
  end

  test "search first, the active filter as a chip that removes itself, + Filter, the count and the action last" do
    render_inline(ResourceToolbar.new(path: "/users", query: { "q" => "mar", "group" => [ "1" ], "record" => "7", "page" => "2" },
                    search_label: "Search by name or email", count: 4, total: 12, filters: FILTERS)) { "ADD" }

    assert_selector "form[role=search][action='/users'][data-turbo-action=replace] input[type=search][name=q][value=mar][placeholder='Search by name or email']"
    assert_selector "form[role=search] input[type=hidden][name='group[]'][value='1']", visible: :all
    assert_selector "[data-filter=group]", text: "Groups: Design"
    assert_selector "[data-filter=group] a[href='/users?q=mar']"
    assert_selector "[role=menuitem][href='/users?group%5B%5D=1&group%5B%5D=2&q=mar']", text: "Groups: Members", visible: :all
    assert_selector "[role=menuitem][aria-current=true]", text: "Groups: Design", visible: :all
    assert_selector "p[aria-live=polite]", text: "4 of 12"
    assert_text "ADD"
  end

  test "says why an action is off and offers no filter without options" do
    render_inline(ResourceToolbar.new(path: "/users", query: {}, search_label: "Search", count: 15, total: 15,
                    filters: [ { param: :group, label: "Groups", options: [] } ], note: "The plan limit of people was reached."))

    assert_text "The plan limit of people was reached."
    assert_no_selector "#resource-filters"
  end

  test "the previews render" do
    %i[ default empty loading error ].each do |scenario|
      render_preview(scenario, from: ResourceToolbarPreview)
      @page = nil
      assert_selector "input[type=search]"
    end
    assert_selector "button[disabled]", text: "Add person"
  end
  test "search carries scalar tabs and legacy nested status filters" do
    render_inline ResourceToolbar.new(path: "/organizations", query: { q: "acme", tab: "creating", filter: { status: [ "requested", "processing" ] } }, search_label: "Search")
    assert_selector "form input[type=hidden][name=tab][value=creating]", visible: :all
    assert_selector "form input[type=hidden][name='filter[status][]'][value=requested]", visible: :all
    assert_selector "form input[type=hidden][name='filter[status][]'][value=processing]", visible: :all
  end
end
