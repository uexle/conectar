require "test_helper"

class StaffHomesControllerTest < ActionDispatch::IntegrationTest
  setup { host! "admin.conectar.localhost" }

  test "requires authentication" do
    get staff_root_url

    assert_redirected_to staff_login_url(host: "admin.conectar.localhost")
  end

  test "shows the home in the new shell when staff is signed in" do
    sign_in_as platform_users(:staff)
    get staff_root_url

    assert_response :success
    assert_select "title", text: "Home · conectar"
    assert_select "html[data-ui]"
    assert_select "#chrome", false
    assert_select "a[href='#main']", text: "Skip to content"
    assert_select "main", count: 1
    assert_select "main#main p", text: "A summary of what matters will appear here."
    assert_select "aside#app-shell-sidebar [data-host=admin] svg"
    assert_select "aside#app-shell-sidebar [data-host=admin]", text: "Administration"
    assert_select "aside [role=menu][aria-label=Project]", false
    assert_equal %w[ home organizations access activity ], css_select("aside#app-shell-sidebar nav a[data-nav-key]").map { |link| link["data-nav-key"] }
    assert_equal %w[ Platform Team ], css_select("aside#app-shell-sidebar nav p").map(&:text)
    assert_select "aside nav a[data-nav-key=home][href=?][aria-current=page]", staff_root_path
    assert_select "aside nav a[data-nav-key=access][href=?]", staff_users_path, text: /People and access/
    assert_select "aside nav a[data-nav-key=activity][href=?]", staff_audit_events_path, text: /Activity/
    assert_select "aside [role=menu][aria-label=Account] a[href=?]", staff_account_path, text: "Account"
    assert_select "aside [role=menu][aria-label=Account] form[action=?]", staff_logout_path
    assert_select "aside button[aria-haspopup=menu]", text: /Staff/
    assert_select "header nav[aria-label=Breadcrumb] [aria-current=page]", text: "Home"
    assert_select "header > div.shrink-0", false
    # The palette goes to the sidebar, the screens of each area and the account; no records, no projects.
    assert_select "dialog[aria-label='Command palette'] a[role=option][href=?]", staff_groups_path, text: /Groups.*People and access/m
    assert_select "dialog[aria-label='Command palette'] a[role=option][href=?]", staff_emails_path, text: /Emails.*Activity/m
    assert_select "dialog[aria-label='Command palette'] a[role=option][href=?]", staff_account_path, text: "Account"
    assert_select "dialog[aria-label='Command palette'] [data-command-palette-target~=recordsGroup]", false
    assert_select "dialog[aria-label='Command palette'] [data-records-url]", false
    assert_select "dialog[aria-label='Command palette'] a[role=option]", text: /Switch to/, count: 0
  end

  test "the rail of the new shell follows the cookie" do
    sign_in_as platform_users(:staff)
    cookies[:chrome_collapsed] = "1"
    get staff_root_url

    assert_select "aside#app-shell-sidebar[data-collapsed=true]"
  end

  test "who reads no users, groups nor roles has no People and access" do
    user = platform_users(:one)
    Platform::Membership.grant_restricted!(platform_user: user, group: platform_groups(:admins))
    platform_roles(:staff).permissions.where(resource: %w[ platform_users groups roles ]).delete_all
    sign_in_as user
    get staff_root_url

    assert_response :success
    assert_select "aside nav a[data-nav-key=access]", false
    assert_select "aside nav a[data-nav-key=activity]"
    assert_select "dialog[aria-label='Command palette'] a[role=option][href=?]", staff_groups_path, false
  end

  test "keeps the legacy chrome with the flag" do
    sign_in_as platform_users(:staff)
    with_new_interface(false) { get staff_root_url }

    assert_response :success
    assert_select "title", text: "Home · conectar"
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
