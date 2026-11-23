require "test_helper"

class Tenant::EmailsControllerTest < ActionDispatch::IntegrationTest
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    provision_organization(platform_users(:two), "beta")
  end

  teardown do
    sign_out
    destroy_tenant "beta", "acme"
    Platform::Organization.delete_all
    Platform::MailDelivery.delete_all
  end

  test "requires authentication" do
    get tenant_emails_url(host: host_for("acme"))

    assert_redirected_to tenant_login_url(host: host_for("acme"))
  end

  test "lists sent emails chronologically in the shared area" do
    create_delivery("acme", to_address: "ana@example.com", subject: "Reset your password")
    latest = create_delivery("acme", to_address: "bob@example.com", subject: "Welcome", mailer: "AuthMailer#code", status: "failed")
    sign_in_tenant "acme", platform_users(:one)

    get tenant_emails_url(host: host_for("acme"))

    assert_response :success
    assert_select "h1", text: "Activity"
    assert_select "nav[aria-label='Activity type'] a[aria-current=page]", text: /Sent emails/
    assert_select "[data-activity-feed] li[data-record-id]", count: 2
    assert_select "[data-activity-feed] li:first-child", text: /bob@example.com/
    assert_select "[data-activity-feed]", text: /ana@example.com/
    assert_select "[data-activity-feed] [role=img][aria-label=Failed]"
    assert_select "[data-activity-feed] a[data-turbo-frame=record_panel][href=?]", tenant_emails_path(record: latest.id)
    assert_select "main header p", text: /SMTP server accepted/
  end

  test "paginates filtered history and keeps counts only in the footer without a failure-count query" do
    52.times { |index| create_delivery("acme", subject: "History #{index}", status: "failed") }
    create_delivery("acme", subject: "Other", status: "sent")
    sign_in_tenant "acme", platform_users(:one)
    queries = []
    capture = ->(*args) { queries << args.last[:sql] }
    ActiveSupport::Notifications.subscribed(capture, "sql.active_record") do
      get tenant_emails_url(host: host_for("acme")), params: { q: "History", status: [ "failed" ] }
    end
    assert_select "[data-activity-feed] li", count: 50
    assert_select "nav[aria-label='Activity type'] a[href='/emails']", text: "Sent emails"
    assert_select "[role=search] ~ div [aria-live=polite]", count: 0
    assert_select "main p", text: /1–50 of 52/
    assert_select "a[href*='page=2']" do |links|
      assert links.any? { |link| link["href"].include?("q=History") && link["href"].include?("failed") }
    end
    counts = queries.select { |sql| sql.match?(/COUNT\(\*\).*mail_deliveries/i) }
    assert_equal 1, counts.size, counts.inspect
    assert counts.first.include?("subject LIKE"), counts.inspect

    get tenant_emails_url(host: host_for("acme")), params: { q: "History", status: [ "failed" ], page: 2 }
    assert_select "[data-activity-feed] li", count: 2
    assert_select "main p", text: /51–52 of 52/
    assert_select "[data-activity-feed] a" do |links|
      assert links.all? { |link| link["href"].include?("page=2") && link["href"].include?("q=History") }
    end
  end

  test "shows the error of a failed delivery" do
    delivery = create_delivery("acme", status: "failed", error_class: "Net::SMTPFatalError", error_message: "550 rejected [email]")
    sign_in_tenant "acme", platform_users(:one)

    get tenant_email_url(delivery, host: host_for("acme"))

    assert_response :success
    assert_select "main h2", text: delivery.subject
    assert_select "main span.inline-flex", text: "Failed"
    assert_select "main", text: /Net::SMTPFatalError/
    assert_select "main", text: /550 rejected \[email\]/
    assert_select "nav[aria-label=Breadcrumb] a", text: "Sent emails"
    assert_select "main a", text: "Edit", count: 0

    get tenant_emails_url(record: delivery.id, host: host_for("acme"))
    assert_select "#record_panel a[data-command='Open page']"
  end

  test "never lists or opens deliveries of another tenant or of the control plane" do
    create_delivery("acme", to_address: "acme-only@example.com")
    create_delivery("beta", to_address: "beta-only@example.com")
    Platform::MailDelivery.create!(mailer: "PasswordsMailer#reset", to_address: "platform-only@example.com", status: "sent")
    sign_in_tenant "acme", platform_users(:one)

    get tenant_emails_url(host: host_for("acme"))

    assert_select "[data-activity-feed] a", text: /acme\-only@example\.com/
    assert_select "[data-activity-feed] a", text: /beta\-only@example\.com/, count: 0
    assert_select "[data-activity-feed] a", text: /platform\-only@example\.com/, count: 0

    # Only beta has a second row: its id does not exist in acme.
    foreign = create_delivery("beta", to_address: "beta-second@example.com")
    get tenant_email_url(foreign, host: host_for("acme"))
    assert_response :not_found

    sign_out
    sign_in_tenant "beta", platform_users(:two)
    get tenant_emails_url(host: host_for("beta"))
    assert_select "[data-activity-feed] a", text: /beta\-only@example\.com/
    assert_select "[data-activity-feed] a", text: /acme\-only@example\.com/, count: 0
  end

  test "forbids a member and hides the nav item" do
    create_delivery("acme")
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
    end
    post tenant_login_url(host: host_for("acme")), params: { email: "member@example.com", password: "password" }

    get tenant_emails_url(host: host_for("acme"))
    assert_response :forbidden

    get tenant_email_url(1, host: host_for("acme"))
    assert_response :forbidden

    get tenant_root_url(host: host_for("acme"))
    assert_select "aside a[href=?]", tenant_emails_path, count: 0
  end

  test "owner covers the new resource through the wildcard and member does not" do
    Tenancy::Record.with_tenant("acme") do
      owner = Organizations::User.find_by!(email: platform_users(:one).email)
      member = Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")

      assert owner.allow?(:emails, :read)
      assert_not member.allow?(:emails, :read)
    end
  end

  test "rejects a portal session and a session from another tenant" do
    sign_in_tenant "acme", platform_users(:one)
    token = cookies[:session_token]

    host! host_for("beta")
    cookies[:session_token] = token
    get tenant_emails_url(host: host_for("beta"))
    assert_redirected_to tenant_login_url(host: host_for("beta"))

    sign_out
    host! "conectar.localhost"
    sign_in_as platform_users(:one)
    get tenant_emails_url(host: host_for("acme"))
    assert_redirected_to tenant_login_url(host: host_for("acme"))
  end

  test "does not serve tenant emails on the admin host or the apex" do
    get "http://admin.conectar.localhost/emails"
    assert_redirected_to staff_login_url(host: "admin.conectar.localhost")

    get "http://conectar.localhost/emails"
    assert_response :not_found
  end

  test "has no route to edit or destroy a delivery" do
    delivery = create_delivery("acme")
    sign_in_tenant "acme", platform_users(:one)

    delete "http://#{host_for("acme")}/emails/#{delivery.id}"
    assert_response :not_found
    patch "http://#{host_for("acme")}/emails/#{delivery.id}", params: { organizations_mail_delivery: { status: "failed" } }
    assert_response :not_found
    assert_equal "sent", Tenancy::Record.with_tenant("acme") { Organizations::MailDelivery.find(delivery.id).status }
  end

  private
  def host_for(slug) = "#{slug}.conectar.localhost"

  def sign_in_tenant(slug, user)
    host! host_for(slug)
    post tenant_login_url(host: host_for(slug)), params: { email: user.email, password: "password" }
  end

  def create_delivery(slug, **attributes)
    Tenancy::Record.with_tenant(slug) do
      Organizations::MailDelivery.create!({
        mailer: "PasswordsMailer#reset",
        subject: "Reset your password",
        to_address: "one@example.com",
        status: "sent"
      }.merge(attributes))
    end
  end
end
