require "application_system_test_case"

class PortalChromeTest < ApplicationSystemTestCase
  test "signed-in portal shows floating sidebar screens and breadcrumbs" do
    visit signup_path
    fill_in "First name", with: "Ada"
    fill_in "Last name", with: "Lovelace"
    fill_in "Email", with: "ada-#{SecureRandom.hex(4)}@example.com"
    fill_in "Password", with: "password"
    fill_in "Confirm password", with: "password"
    click_on "Create account"

    assert_current_path dashboard_path
    assert_selector "h1", text: "Organization"
    assert_selector ".breadcrumbs", text: "Organization"
    assert_no_selector "header"
    assert_no_text "Product"

    within "aside" do
      assert_link "Organization", href: dashboard_path
      assert_link "Plan", href: plan_path
      assert_link "Account", href: account_path
      assert_selector "a[aria-current=page]", text: "Organization"
      assert_field "sidebar-search"
      assert_text "Ada Lovelace"
      assert_text "Free"
      assert_button "Collapse sidebar"
    end

    fill_in "sidebar-search", with: "acc"
    assert_link "Account"
    assert_no_link "Organization"
    assert_no_link "Plan"
    fill_in "sidebar-search", with: ""

    find("body").send_keys [ :control, "k" ]
    assert_selector "input#sidebar-search:focus"

    within "aside" do
      click_link "Plan"
    end
    assert_current_path plan_path
    assert_selector "h1", text: "Plan"
    assert_selector ".breadcrumbs", text: /Organization/
    assert_selector ".breadcrumbs", text: /Plan/
    assert_selector "aside a[aria-current=page]", text: "Plan"

    within "aside" do
      click_link "Account"
    end
    assert_current_path account_path
    assert_selector "h1", text: "Account"
    assert_selector "aside a[aria-current=page]", text: "Account"
  end
end
