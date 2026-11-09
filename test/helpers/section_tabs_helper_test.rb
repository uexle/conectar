require "test_helper"

class SectionTabsHelperTest < ActionView::TestCase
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
end
