require "test_helper"

class SectionTabsHelperTest < ActionView::TestCase
  test "carries the active section, search and multiple filter values through a detail form" do
    html = detail_query_fields(section: "groups", q: "ada", group: [ "1", "2" ])

    assert_includes html, %(name="section" value="groups")
    assert_includes html, %(name="q" value="ada")
    assert_equal 2, html.scan(%(name="group[]")).size
  end

  test "a tab's path keeps the query and sets the section" do
    controller.request.path = "/account"
    controller.request.query_string = "q=ana&section=old"

    assert_equal "/account?q=ana&section=account-security", section_tab_path("account-security")
  end

  test "outside a tabbed layout nothing hides" do
    assert_not settings_tab_hidden?("account-profile")
  end

  test "inside one, another tab's section hides and an id the layout does not list raises" do
    settings_tabs(%w[ account-profile account-security ], "account-security")

    assert settings_tab_hidden?("account-profile")
    assert_not settings_tab_hidden?("account-security")
    assert_not settings_tab_hidden?(nil)
    assert_raises(ArgumentError) { settings_tab_hidden?("account-typo") }
  end

  test "a form that is a section keeps the caller's classes beside the tab's" do
    settings_tabs(%w[ settings-environment settings-api ], "settings-environment")

    html = settings_section_form_with(id: "settings-api", url: "/settings", class: "extra") { "" }
    assert_includes html, 'class="scroll-mt-6 extra max-xl:hidden"'
  end
end
