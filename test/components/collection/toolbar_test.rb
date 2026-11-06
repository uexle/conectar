require "test_helper"

class Collection::ToolbarTest < ViewComponent::TestCase
  LABELS = { "status" => "Status" }.freeze

  test "the search keeps the filters and the order and submits as you type" do
    render_toolbar(q: "acme", filter: { status: %w[ success error ] }, sort: "name", dir: "desc")

    assert_selector "form[role=search][action='/orgs'][method=get][data-turbo-action=replace]"
    assert_selector "input[type=search][name=q][value=acme][aria-label='Search organizations'][data-action='input->collection#search']"
    assert_selector "input[type=hidden][name='filter[status][]'][value=success]", visible: :all
    assert_selector "input[type=hidden][name='filter[status][]'][value=error]", visible: :all
    assert_selector "input[type=hidden][name=sort][value=name]", visible: :all
    assert_selector "input[type=hidden][name=dir][value=desc]", visible: :all
  end

  test "each active filter is a chip that removes itself, and the menu toggles every value" do
    render_toolbar(filter: { status: %w[ success error ] })

    assert_selector "[data-filter=status].h-8", text: "Status: Ready, Error"
    assert_selector "[data-filter=status] a[aria-label='Remove the Status filter'][href='/orgs']"
    assert_selector "[role=menu] a[role=menuitem][aria-current=true]", count: 2
    assert_selector "[role=menu] a[role=menuitem][href='/orgs?#{{ filter: { status: %w[ error ] } }.to_query}']", text: "Status: Ready"
    assert_selector "[role=menu] a[role=menuitem][href='/orgs?#{{ filter: { status: %w[ success error canceled ] } }.to_query}']", text: "Status: Canceled"
    assert_selector "a[href='/orgs']", text: "Clear filters"
  end

  test "without a search, filter or order there is nothing to clear" do
    render_toolbar

    assert_no_selector "[data-filter]"
    assert_no_text "Clear filters"
    assert_selector "button.border-dashed.rounded-full.h-8[aria-haspopup=menu][popovertarget=collection-filters-panel]", text: "Filter"
  end

  test "the previews render" do
    %w[ default filtered dark ].each do |scenario|
      render_preview(scenario, from: Collection::ToolbarPreview)
      assert_selector "form[role=search]"
    end
  end

  private

  test "the search comes first and the block's actions last" do
    render_inline(Collection::Toolbar.new(listing: Formable::Listing.for(Platform::Organization, ActionController::Parameters.new({})),
      path: "/orgs", url: ->(**) { "/orgs" }, labels: LABELS, search_label: "Search organizations")) { "<a href='/new'>New</a>".html_safe }

    assert_selector "div > form[role=search]:first-child"
    assert_selector "div > div.ml-auto:last-child a[href='/new']", text: "New"
  end

  def render_toolbar(**params)
    listing = Formable::Listing.for(Platform::Organization, ActionController::Parameters.new(params))
    url = ->(**changes) { query = params.merge(changes).compact.to_query; query.empty? ? "/orgs" : "/orgs?#{query}" }
    render_inline(Collection::Toolbar.new(listing:, path: "/orgs", url:, labels: LABELS, search_label: "Search organizations"))
  end
end
