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
    assert_select "aside#app-shell-sidebar [data-host]", false
    assert_select "aside#app-shell-sidebar", text: /Administration/, count: 0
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
    assert_select "dialog[aria-label='Command palette'] a[role=option][href=?]", staff_account_path, text: /\AAccount\s*G M\z/
    assert_equal({ "H" => staff_root_path, "O" => staff_organizations_path, "U" => staff_users_path, "A" => staff_audit_events_path, "M" => staff_account_path },
                 css_select("dialog a[data-go-key]").to_h { |link| [ link["data-go-key"], link["href"] ] })
    # The home's actions in the palette, with no key: the creation queue, every organization, all the activity.
    assert_select "main a[data-command='View the creation queue'][href=?]", staff_organizations_path(tab: "creating")
    assert_select "main a[data-command='View all organizations'][href=?]", staff_organizations_path
    assert_select "main a[data-command='View all platform activity'][href=?]", staff_audit_events_path
    assert_select "main [data-command-shortcut]", false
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
      assert_equal card_paths.values.flatten, css_select("#home-attention nav a").map { |link| link["href"] }
      assert_card card_paths[:organizations].first, "Environments with errors", 2, "Oldest: about 3 hours ago"
      assert_card card_paths[:organizations].last, "Queued or creating", 3, "Live"
      assert_card card_paths[:emails].first, "Failed emails", 1, "In the last 24 hours"
      assert_card card_paths[:platform_users].first, "New sign-ups", 1, "In the last 7 days"
    end
  end

  test "a calm day offers recent sign-ups without incident counters" do
    sign_in_as platform_users(:staff)
    get staff_root_url(host: "admin.conectar.localhost")
    assert_response :success
    assert_select "#home-attention", text: /Nothing needs attention now/
    assert_select "#home-attention nav", false
    assert_select "#home-attention a[href=?]", staff_users_path(created: "7d")
    assert_select "#home-provisionings", text: /No environments queued/
  end

  test "support sees registry and sign-ups but no mail or audit" do
    platform_roles(:staff).permissions.where.not(resource: %w[ organizations platform_users ]).delete_all
    seed_activity
    sign_in_as platform_users(:staff)
    sql = capture_queries { get staff_root_url(host: "admin.conectar.localhost") }
    assert_response :success
    assert_select "#home-provisionings"
    assert_select "#home-organizations form[role=search][action=?] input[name=q]", staff_organizations_path
    assert_select "#home-attention nav a", count: 3
    assert_select "#home-activity", false
    assert sql.none? { |query| query.match?(/FROM "(?:platform_mail_deliveries|platform_audit_events)"/) }
    assert_equal [ "View the creation queue", "View all organizations" ], css_select("main [data-command]").map { |link| link["data-command"] }
  end

  test "an auditor sees only activity and does not read the registry or mail" do
    platform_roles(:staff).permissions.where.not(resource: "audit").delete_all
    sign_in_as platform_users(:staff)
    sql = capture_queries { get staff_root_url(host: "admin.conectar.localhost") }
    assert_response :success
    assert_select "#home-activity"
    assert_select "#home-organizations, #home-provisionings, #home-attention, turbo-cable-stream-source", false
    assert_equal [ "View all platform activity" ], css_select("main [data-command]").map { |link| link["data-command"] }
    assert sql.none? { |query| query.match?(/FROM "(?:platform_organizations|platform_mail_deliveries)"/) }
  end

  test "no readable resources gets an empty home without resource queries" do
    platform_roles(:staff).permissions.delete_all
    sign_in_as platform_users(:staff)
    sql = capture_queries { get staff_root_url(host: "admin.conectar.localhost") }
    assert_response :success
    assert_select "main h2", text: "A summary of what matters will appear here."
    assert_select "main a, turbo-cable-stream-source", false
    assert sql.none? { |query| query.match?(/FROM "(?:platform_organizations|platform_mail_deliveries|platform_audit_events)"/) }
  end

  test "registry rows are bounded and deterministic and show phase progress without retry" do
    sign_in_as platform_users(:staff)
    organizations = 7.times.map { create_organization("processing") }
    organizations.each { |organization| organization.update_columns(created_at: Time.current, provisioning_phase: "database") }
    get staff_root_url(host: "admin.conectar.localhost")
    assert_response :success
    assert_equal organizations.first(5).map(&:name), css_select("#home-provisionings ul a").map(&:text)
    assert_equal organizations.last(5).reverse.map { |org| staff_organizations_path(record: org.id) }, css_select("#home-organizations ul a").map { |a| a["href"] }
    assert_select "#home-provisionings progress[value='40']", count: 5
    assert_select "main form[method=post]", false
    source = css_select("turbo-cable-stream-source[channel=StaffProvisioningChannel]").sole
    token = source["signed-stream-name"]
    assert_equal "staff_provisioning", StaffProvisioningChannel.verified_stream_name(token)
    assert_nil Turbo::StreamsChannel.verified_stream_name(token)
  end

  test "activity is limited to five newest events including denied outcomes without payload" do
    sign_in_as platform_users(:staff)
    events = 7.times.map do |index|
      Platform::AuditEvent.create!(action: "request.denied", category: "authentication", outcome: "denied", actor_label: "Auditor", source: "web", metadata: { private: "hiddenpayload" }, created_at: Time.current)
    end
    get staff_root_url(host: "admin.conectar.localhost")
    assert_response :success
    assert_equal events.last(5).reverse.map { |event| staff_audit_events_path(record: event.id) }, css_select("#home-activity ol a").map { |a| a["href"] }
    assert_select "#home-activity", text: /Denied/
    assert_no_match "hiddenpayload", response.body
  end

  test "query budget stays constant with registry owners and activity and never opens tenants" do
    sign_in_as platform_users(:staff)
    seed_activity
    first = capture_queries { get staff_root_url(host: "admin.conectar.localhost") }
    6.times { seed_activity }
    more = capture_queries { get staff_root_url(host: "admin.conectar.localhost") }
    assert_equal first.size, more.size
    assert_equal 12, more.size
    assert_equal [ "primary" ], @query_databases.uniq
    assert more.none? { |query| query.match?(/organizations_(?:users|models|projects)/) }
  end

  private
  def capture_queries
    queries = []
    @query_databases = []
    callback = ->(*, payload) do
      @query_databases << payload[:connection].pool.db_config.name
      queries << payload[:sql] unless payload[:name].in?([ "SCHEMA", "TRANSACTION" ]) || payload[:cached]
    end
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { yield }
    queries
  end

  def card_paths
    {
      organizations: [ staff_organizations_path(tab: "error"), staff_organizations_path(tab: "creating") ],
      emails: [ staff_emails_path(status: [ "failed" ], period: "24h") ],
      platform_users: [ staff_users_path(created: "7d") ]
    }
  end

  def assert_card(path, label, count, caption)
    assert_select "#home-attention nav a[href=?]", path, count: 1 do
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
