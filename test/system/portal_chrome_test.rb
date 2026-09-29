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
    assert_no_selector "h1"
    assert_selector ".breadcrumbs", text: "Home"
    assert_no_selector "header"
    assert_no_text "Product"

    within "aside" do
      assert_link "Home", href: dashboard_path
      assert_link "Organization", href: organization_path
      assert_link "Subscription", href: plan_path
      assert_link "Account", href: account_path
      assert_selector "a[aria-current=page]", text: "Home"
      assert_field "sidebar-search"
      assert_text "Ada Lovelace"
      assert_text "Free"
      assert_button "Collapse sidebar"
    end

    within "aside" do
      fill_in "sidebar-search", with: "acc"
      assert_selector "li[data-sidebar-target=item][data-label=account]:not([hidden])"
      assert_selector "li[data-sidebar-target=item][data-label=home][hidden]", visible: :hidden
      assert_link "Account"
      assert_no_link "Home"
      assert_no_link "Organization"
      assert_no_link "Subscription"
      fill_in "sidebar-search", with: ""
      assert_selector "li[data-sidebar-target=item][data-label=home]:not([hidden])"
    end

    find("body").send_keys [ :control, "k" ]
    assert_selector "input#sidebar-search:focus"

    within "aside" do
      click_link "Organization"
    end
    assert_current_path organization_path
    assert_no_selector "h1"
    assert_selector ".breadcrumbs", text: /Organization/
    assert_selector "aside a[aria-current=page]", text: "Organization"
    assert_text "Create your environment"

    within "aside" do
      click_link "Subscription"
    end
    assert_current_path plan_path
    assert_no_selector "h1"
    assert_selector ".breadcrumbs", text: /Subscription/
    assert_selector "aside a[aria-current=page]", text: "Subscription"

    within "aside" do
      click_link "Account"
    end
    assert_current_path account_path
    assert_no_selector "h1"
    assert_selector "aside a[aria-current=page]", text: "Account"
  end

  test "keeps the desktop sidebar collapsed across navigation" do
    visit signup_path
    fill_in "First name", with: "Ada"
    fill_in "Last name", with: "Lovelace"
    fill_in "Email", with: "ada-#{SecureRandom.hex(4)}@example.com"
    fill_in "Password", with: "password"
    fill_in "Confirm password", with: "password"
    click_on "Create account"

    within "aside" do
      click_button "Collapse sidebar"
    end
    assert_selector "#chrome[data-collapsed=true]"

    find("aside a[href='#{organization_path}']").click

    assert_current_path organization_path
    assert_selector "#chrome[data-collapsed=true]"
    assert_selector "aside button[aria-label='Open sidebar']"
    assert_no_selector "aside button[aria-label='Collapse sidebar']"
  end
end
