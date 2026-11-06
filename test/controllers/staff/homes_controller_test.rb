require "test_helper"

class Staff::HomesControllerTest < ActionDispatch::IntegrationTest
  setup { host! "admin.conectar.localhost" }

  test "requires authentication" do
    get staff_root_url(host: "admin.conectar.localhost")

    assert_redirected_to staff_login_url(host: "admin.conectar.localhost")
  end

  test "shows the home in the new shell when staff is signed in" do
    sign_in_as platform_users(:staff)
    get staff_root_url(host: "admin.conectar.localhost")

    assert_response :success
    assert_select "title", text: "Home · conectar"
    assert_select "html[data-ui]"
    assert_select "#chrome", false
    assert_select "a[href='#main']", text: "Skip to content"
    assert_select "main", count: 1
    assert_select "main#main h1", text: /Good (morning|afternoon|evening), Staff/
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
    get staff_root_url(host: "admin.conectar.localhost")

    assert_select "aside#app-shell-sidebar[data-collapsed=true]"
  end

  test "who reads no users, groups nor roles has no People and access" do
    user = platform_users(:one)
    Platform::Membership.grant_restricted!(platform_user: user, group: platform_groups(:admins))
    platform_roles(:staff).permissions.where(resource: %w[ platform_users groups roles ]).delete_all
    sign_in_as user
    get staff_root_url(host: "admin.conectar.localhost")

    assert_response :success
    assert_select "aside nav a[data-nav-key=access]", false
    assert_select "aside nav a[data-nav-key=activity]"
    assert_select "dialog[aria-label='Command palette'] a[role=option][href=?]", staff_groups_path, false
  end

  test "keeps the legacy chrome with the flag" do
    sign_in_as platform_users(:staff)
    with_new_interface(false) { get staff_root_url(host: "admin.conectar.localhost") }

    assert_response :success
    assert_select "title", text: "Home · conectar"
    assert_select "#chrome"
    assert_select "#app-shell-sidebar", false
    assert_select "main h1", text: /Good (morning|afternoon|evening), Staff/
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
    get staff_root_url(host: "admin.conectar.localhost")

    assert_redirected_to staff_login_url(host: "admin.conectar.localhost")
  end

  test "does not serve the staff home on the apex" do
    get "http://conectar.localhost/"

    assert_response :success
    assert_select "h1", text: /Good (morning|afternoon|evening), Staff/, count: 0
  end

  test "greets by the application time zone at each boundary" do
    { [ 4, 59 ] => "evening", [ 5, 0 ] => "morning", [ 11, 59 ] => "morning",
      [ 12, 0 ] => "afternoon", [ 17, 59 ] => "afternoon", [ 18, 0 ] => "evening" }.each do |(hour, minute), greeting|
      travel_to Time.zone.local(2030, 1, 2, hour, minute) do
        sign_in_as platform_users(:staff)
        get staff_root_url(host: "admin.conectar.localhost")

        assert_response :success
        assert_select "main h1", text: "Good #{greeting}, Staff"
        assert_select "main p", text: "What needs attention today. Each card opens the corresponding list."
      end
    end
  end

  test "shows live counts in order and links to the corresponding lists" do
    travel_to Time.zone.local(2030, 1, 2, 12) do
      sign_in_as platform_users(:staff)
      seed_activity(updated_at: 3.hours.ago, mail_at: 24.hours.ago, user_at: 7.days.ago)
      create_organization("error", updated_at: 1.hour.ago)
      %w[ requested processing success canceled ].each { |status| create_organization(status) }
      create_delivery("failed", 24.hours.ago - 1.second)
      create_delivery("sent", Time.current)
      create_user(created_at: 7.days.ago - 1.second)

      get staff_root_url(host: "admin.conectar.localhost")

      assert_response :success
      assert_equal card_paths.values.flatten, css_select("main a").map { |link| link["href"] }
      assert_card card_paths[:organizations].first, "Environments with errors", 2, "Oldest: about 3 hours ago"
      assert_card card_paths[:organizations].last, "Queued or creating", 3, "Live"
      assert_card card_paths[:emails].first, "Failed emails", 1, "In the last 24 hours"
      assert_card card_paths[:platform_users].first, "New sign-ups", 1, "In the last 7 days"
    end
  end

  test "shows zero with neutral dots when there is nothing to count" do
    travel_to Time.zone.local(2030, 1, 2, 12) do
      sign_in_as platform_users(:staff)
      get staff_root_url(host: "admin.conectar.localhost")

      assert_response :success
      assert_select "main a strong", text: "0", count: 4
      assert_select "main a .bg-ui-text-3", count: 4
      assert_card card_paths[:organizations].first, "Environments with errors", 0, "None"
    end
  end

  %i[ organizations emails platform_users ].each do |resource|
    test "shows only cards for #{resource} when it is the only readable resource" do
      platform_roles(:staff).permissions.where.not(resource: resource.to_s).delete_all
      sign_in_as platform_users(:staff)
      get staff_root_url(host: "admin.conectar.localhost")

      assert_response :success
      assert_equal card_paths.fetch(resource), css_select("main a").map { |link| link["href"] }
    end
  end

  test "keeps a fixed query budget with all cards and skips the count queries without permissions" do
    sign_in_as platform_users(:staff)
    seed_activity

    assert_queries_count(8) { get staff_root_url(host: "admin.conectar.localhost") }
    assert_response :success

    2.times { seed_activity }
    assert_queries_count(8) { get staff_root_url(host: "admin.conectar.localhost") }
    assert_response :success

    platform_roles(:staff).permissions.where(resource: %w[ organizations emails platform_users ]).delete_all
    assert_queries_count(4) { get staff_root_url(host: "admin.conectar.localhost") }
    assert_response :success
    assert_select "main h1", text: /Good (morning|afternoon|evening), Staff/
    assert_select "main h2", text: "A summary of what matters will appear here."
    assert_select "main a", count: 0
  end

  private
  def card_paths
    {
      organizations: [ staff_organizations_path(tab: "error"), staff_organizations_path(tab: "creating") ],
      emails: [ staff_emails_path(status: [ "failed" ]) ],
      platform_users: [ staff_users_path ]
    }
  end

  def assert_card(path, label, count, caption)
    assert_select "main a[href=?]", path, count: 1 do
      assert_select "span", text: label
      assert_select "strong", text: count.to_s
      assert_select "span", text: caption
    end
  end

  def seed_activity(updated_at: Time.current, mail_at: Time.current, user_at: Time.current)
    create_organization("error", updated_at:)
    create_organization("canceling")
    create_delivery("failed", mail_at)
    create_user(created_at: user_at)
  end

  def create_user(created_at: 8.days.ago)
    Platform::User.create!(first_name: "Test", last_name: "User", email: "#{SecureRandom.hex(8)}@example.test",
                           password: "password", created_at:)
  end

  def create_organization(status, updated_at: Time.current)
    Platform::Organization.create!(name: "Test environment", slug: "org#{SecureRandom.hex(6)}",
                                   status:, updated_at:, created_by: create_user)
  end

  def create_delivery(status, created_at)
    Platform::MailDelivery.create!(mailer: "TestMailer", to_address: "inbox@example.test", status:, created_at:)
  end
end
