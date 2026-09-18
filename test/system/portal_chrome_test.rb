require "application_system_test_case"

class PortalChromeTest < ApplicationSystemTestCase
  test "signed-in portal shows sidebar screens, breadcrumbs and profile logout" do
    visit signup_path
    fill_in "First name", with: "Ada"
    fill_in "Last name", with: "Lovelace"
    fill_in "Email", with: "ada-#{SecureRandom.hex(4)}@example.com"
    fill_in "Password", with: "password"
    fill_in "Confirm password", with: "password"
    click_on "Create account"

    assert_current_path dashboard_path
    assert_selector "h1", text: "Organization"
    assert_text "You do not have an environment yet."
    assert_no_text "Product"
    assert_selector ".breadcrumbs", text: "Organization"
    assert_button "Open organization", disabled: true

    within ".drawer-side" do
      assert_link "Organization", href: dashboard_path
      assert_link "Plan", href: plan_path
      assert_link "Account", href: account_path
      assert_selector "a[aria-current=page]", text: "Organization"
      assert_text "Ada Lovelace"
      assert_text "Collapse sidebar"
    end

    within ".drawer-side" do
      click_link "Plan"
    end
    assert_current_path plan_path
    assert_selector "h1", text: "Plan"
    assert_selector ".breadcrumbs", text: "Plan"
    assert_selector ".drawer-side a[aria-current=page]", text: "Plan"

    within ".drawer-side" do
      click_link "Account"
    end
    assert_current_path account_path
    assert_selector "h1", text: "Account"
    assert_selector ".breadcrumbs", text: "Account"
    assert_selector ".drawer-side a[aria-current=page]", text: "Account"
  end
end
