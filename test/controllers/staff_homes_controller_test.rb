require "test_helper"

class StaffHomesControllerTest < ActionDispatch::IntegrationTest
  setup { host! "admin.conectar.localhost" }

  test "requires authentication" do
    get staff_root_url

    assert_redirected_to staff_login_url(host: "admin.conectar.localhost")
  end

  test "shows the home when staff is signed in" do
    sign_in_as platform_users(:staff)
    get staff_root_url

    assert_response :success
    assert_select "title", text: "Home · conectar"
    # The new interface reaches every host; admin and portal keep the legacy chrome until F6.
    assert_select "html[data-ui]"
    assert_select "#chrome"
    assert_select "#app-shell-sidebar", false
    assert_select "h1", false
    assert_select "p", text: "A summary of what matters will appear here."
    assert_select ".card.card-border.bg-base-200", count: 1
    assert_select "aside a[href=?][aria-current=page]", staff_root_path, text: /Home/
    assert_select "aside a[href=?]", staff_organizations_path, text: /Organizations/
    assert_select "aside a[href=?]", staff_account_path, text: /Account/
    %w[ platform access activity settings ].each do |section|
      assert_select "aside button[aria-expanded=true][data-section=?]", section, count: 1
      assert_select "aside li[data-section-rail=?] button[data-rail-flyout=?]", section, "chrome-flyout-#{section}"
    end
    assert_select "aside li[data-key=home]:not([data-section])"
    assert_select "aside li[data-section=platform][data-key=organizations]"
    %w[ users groups roles ].each { |key| assert_select "aside li[data-section=access][data-key=?]", key }
    assert_select "aside li[data-section=activity][data-key=emails]"
    assert_select "aside li[data-section=settings][data-key=account]"
    assert_select "aside li[role=separator][data-section-part]", count: 4
    assert_select "aside li[data-key=home] a[data-rail-label][aria-label]"
    assert_select "aside a#chrome-sidebar-lockup[href=?]", staff_root_path
    assert_select "form[action=?] button[aria-label=?]", staff_logout_path, "Log out"
    assert_select ".breadcrumbs", text: /Home/
    assert_select "a[href*=signup]", false
    assert_select "a[href*=dashboard]", false
    assert_select "a[href*=admin]", false
  end

  test "rejects a signed-in portal user" do
    sign_in_as platform_users(:one)
    get staff_root_url

    assert_redirected_to staff_login_url(host: "admin.conectar.localhost")
  end

  test "does not serve the staff home on the apex" do
    get "http://conectar.localhost/"

    assert_response :success
    assert_select "p", text: "A summary of what matters will appear here.", count: 0
  end
end
