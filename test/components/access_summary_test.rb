require "test_helper"

class AccessSummaryTest < ViewComponent::TestCase
  test "one card per reach with the groups that grant it and its sentences" do
    render_preview(:default, from: AccessSummaryPreview)
    @page = nil

    assert_selector "[data-access-summary] section[data-reach='*'][aria-label=Acme]" do
      assert_selector "h4", text: "Acme"
      assert_selector "p", text: "via Design, Members, and Vault"
      assert_selector "p", text: "See people"
      assert_selector "p", text: "See their own groups"
      assert_selector "p", text: "Edit settings"
    end
    assert_selector "section[data-reach=store] p", text: "See, create, edit, and remove tables"
  end

  test "names only readable groups and counts the others" do
    render_preview(:error, from: AccessSummaryPreview)
    @page = nil

    assert_selector "section[data-reach='*'] p", text: "via Design, Members, and 1 other group"
  end

  test "says when the person cannot do anything" do
    render_preview(:empty, from: AccessSummaryPreview)
    @page = nil

    assert_selector "[data-access-summary] p", text: "Cannot do anything here yet."
  end

  test "the loading preview renders" do
    render_preview(:loading, from: AccessSummaryPreview)
    @page = nil
    assert_selector "[aria-busy=true]"
  end
end
