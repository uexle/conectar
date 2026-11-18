require "test_helper"

class Ui::GuideNavTest < ViewComponent::TestCase
  include ComponentTestHelper

  GROUPS = [ { label: "Começo", items: [
    { label: "Obter um token", href: "/docs/token", method: "POST" },
    { label: "Paginação", href: "/docs/pagination", current: true }
  ] } ].freeze

  test "renders the search, the group and the current item with aria-current" do
    render_inline(Ui::GuideNav.new(label: "Seções do guia", search_label: "Buscar no guia", select_label: "Nesta página", groups: GROUPS))

    assert_selector "nav[aria-label='Seções do guia'] input[type=search][aria-label='Buscar no guia'][placeholder='Buscar no guia']"
    assert_selector "nav li[data-ui--guide-nav-target=item][data-label='Obter um token'] a[href='/docs/token'] span", text: "POST"
    assert_selector "nav a[aria-current=page][href='/docs/pagination']", text: "Paginação"
    assert_selector "nav a[aria-current]", count: 1
    assert_selector "p[data-ui--guide-nav-target=empty][hidden]", visible: :all, text: "No matches"
  end

  test "an empty polite status region carries the counts the search announces" do
    render_inline(Ui::GuideNav.new(label: "L", search_label: "S", select_label: "N", groups: GROUPS, query: "paginacao"))

    status = page.find("nav p[role=status][aria-live=polite][data-ui--guide-nav-target=status]", visible: :all)
    assert_empty status.text(:all)
    root = page.find("[data-controller='ui--guide-nav']")
    assert_equal [ "%{count} section", "%{count} sections", "No matches" ],
                 %w[one other empty].map { |key| root["data-ui--guide-nav-#{key}-value"] }
  end

  test "below lg a labelled select opens the chosen section" do
    render_inline(Ui::GuideNav.new(id: "guide", label: "L", search_label: "S", select_label: "Nesta página", groups: GROUPS))

    assert_selector "label[for=guide-select]", text: "Nesta página"
    assert_selector "select#guide-select option", count: 2
    assert_equal Ui::GuideNav::SELECT_ACTIONS, page.find("select#guide-select")["data-action"]
    assert_selector "option[selected][value='/docs/pagination']", text: "Começo · Paginação"
  end

  test "an initial query filters the items, accents aside, and says when none is left" do
    render_inline(Ui::GuideNav.new(label: "L", search_label: "S", select_label: "N", groups: GROUPS, query: "paginacao"))
    assert_selector "li[hidden][data-label='Obter um token']", visible: :all
    assert_selector "li:not([hidden])[data-label='Paginação']"

    render_inline(Ui::GuideNav.new(label: "L", search_label: "S", select_label: "N", groups: GROUPS, query: "zzz"))
    assert_selector "p[data-ui--guide-nav-target=empty]:not([hidden])", text: "No matches"
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::GuideNavPreview
  end
end
