require "test_helper"

class Staff::EmailsControllerTest < ActionDispatch::IntegrationTest
  setup { host! "admin.conectar.localhost" }

  test "requires authentication" do
    get staff_emails_path

    assert_redirected_to staff_login_url(host: "admin.conectar.localhost")
  end

  test "lists sent emails chronologically in the shared area" do
    create_delivery(to_address: "ana@example.com", subject: "Reset your password")
    latest = create_delivery(to_address: "bob@example.com", subject: "Welcome", mailer: "AuthMailer#code", status: "failed")
    sign_in_as platform_users(:staff)

    get staff_emails_path

    assert_response :success
    assert_select "h1", text: "Activity"
    assert_select "nav[aria-label='Activity type'] a[aria-current=page]", text: /Sent emails/
    assert_select "[data-activity-feed] li[data-record-id]", count: 2
    assert_select "[data-activity-feed] li:first-child", text: /bob@example.com/
    assert_select "[data-activity-feed]", text: /ana@example.com/
    assert_select "[data-activity-feed] [role=img][aria-label=Failed]"
    assert_select "[data-activity-feed] a[data-turbo-frame=record_panel][href=?]", staff_emails_path(record: latest.id)
    assert_select "main", text: /SMTP server accepted/
  end

  test "filters by status and searches recipient, subject and mailer" do
    sign_in_as platform_users(:staff)
    create_delivery(to_address: "ana@example.com")
    create_delivery(to_address: "bob@example.com", subject: "Your code", mailer: "AuthMailer#code", status: "failed")

    get staff_emails_path(host: admin_host), params: { filter: "failed" }
    assert_select "[data-activity-feed] a", text: /bob@example\.com/
    assert_select "[data-activity-feed] a", text: /ana@example\.com/, count: 0

    get staff_emails_path(host: admin_host), params: { q: "ana@" }
    assert_select "[data-activity-feed] a", text: /ana@example\.com/
    assert_select "[data-activity-feed] a", text: /bob@example\.com/, count: 0

    get staff_emails_path(host: admin_host), params: { q: "Your code" }
    assert_select "[data-activity-feed] a", text: /bob@example\.com/
    assert_select "[data-activity-feed] a", text: /ana@example\.com/, count: 0

    get staff_emails_path(host: admin_host), params: { q: "AuthMailer" }
    assert_select "[data-activity-feed] a", text: /bob@example\.com/
    assert_select "[data-activity-feed] a", text: /ana@example\.com/, count: 0
  end

  test "shows a sent delivery without error fields" do
    sign_in_as platform_users(:staff)
    delivery = create_delivery(to_address: "ana@example.com")

    get staff_email_path(delivery)

    assert_response :success
    assert_select "main h2", text: delivery.subject
    assert_select "main", text: /ana@example.com/
    assert_select "main span.inline-flex", text: "Sent"
    assert_select "main dt", text: "Error message", count: 0
    assert_select "header nav[aria-label=Breadcrumb] a", text: "Sent emails"
    assert_select "main a", text: "Edit", count: 0
    assert_select "main button", text: "Delete", count: 0
  end

  test "shows the error of a failed delivery" do
    sign_in_as platform_users(:staff)
    delivery = create_delivery(status: "failed", error_class: "Net::SMTPFatalError", error_message: "550 rejected [email]")

    get staff_email_path(delivery)

    assert_response :success
    assert_select "main span.inline-flex", text: "Failed"
    assert_select "main", text: /Net::SMTPFatalError/
    assert_select "main", text: /550 rejected \[email\]/
  end

  test "has no route to edit or destroy a delivery" do
    sign_in_as platform_users(:staff)
    delivery = create_delivery

    assert_no_difference -> { Platform::MailDelivery.count } do
      delete "http://admin.conectar.localhost/emails/#{delivery.id}"
    end
    assert_response :not_found
    patch "http://admin.conectar.localhost/emails/#{delivery.id}", params: { platform_mail_delivery: { status: "failed" } }
    assert_response :not_found
    post "http://admin.conectar.localhost/emails"
    assert_response :not_found
    assert_equal "sent", delivery.reload.status
  end

  test "forbids staff without the emails permission" do
    user = platform_users(:one)
    Platform::Membership.grant_restricted!(platform_user: user, group: platform_groups(:admins))
    platform_roles(:staff).permissions.where(resource: "emails").delete_all
    delivery = create_delivery

    sign_in_as user
    get staff_emails_path
    assert_response :forbidden
    get staff_email_path(delivery, host: admin_host)
    assert_response :forbidden
    assert_select "aside#app-shell-sidebar"
    assert_select "main", count: 1
    assert_select "header nav[aria-label=Breadcrumb] a", false
    assert_select "header nav[aria-label=Breadcrumb] [aria-current=page]", text: "You don't have access to this page"
    assert_select "main h1", text: "You don't have access to this page"
    assert_select "main a[href=?]", staff_root_path, text: "Back to start"
    assert_select "main a", text: "See your groups", count: 0

    get staff_email_path(delivery, format: :json)
    assert_response :forbidden
    assert_empty response.body

    get staff_root_path(host: admin_host)
    assert_select "aside a[href=?]", staff_emails_path, count: 0
  end

  test "rejects a signed-in portal user" do
    sign_in_as platform_users(:one)
    get staff_emails_path

    assert_redirected_to staff_login_url(host: "admin.conectar.localhost")
  end

  test "does not serve emails on the apex or a tenant host" do
    sign_in_as platform_users(:staff)

    get "http://conectar.localhost/emails"
    assert_response :not_found

    get "http://acme.conectar.localhost/emails"
    assert_response :not_found
  end

  test "never lists tenant deliveries" do
    sign_in_as platform_users(:staff)
    Tenancy::Record.create_tenant("emailsa") do
      Organizations::MailDelivery.create!(mailer: "PasswordsMailer#reset", to_address: "tenant-only@example.com", status: "sent")
    end

    get staff_emails_path

    assert_select "[data-activity-feed] a", text: /tenant\-only@example\.com/, count: 0
  ensure
    destroy_tenant "emailsa"
  end

  test "email-only staff enters Activity through emails and cannot see the audit tab" do
    user = platform_users(:one)
    Platform::Membership.grant_restricted!(platform_user: user, group: platform_groups(:admins))
    platform_roles(:staff).permissions.where(resource: "audit").delete_all
    sign_in_as user

    get staff_emails_path
    assert_response :success
    assert_select "nav[aria-label='Activity type'] a", count: 1
    assert_select "aside a[data-nav-key=activity][href=?]", staff_emails_path
    get staff_audit_events_path
    assert_response :forbidden
  end

  test "combines search and result without a tab counter and opens the failed mail panel" do
    sign_in_as platform_users(:staff)
    failed = create_delivery(status: "failed", subject: "Reset", error_class: "Net::SMTPFatalError", error_message: "550 rejected one@example.com")
    create_delivery(status: "failed", subject: "Other", mailer: "OtherMailer#notice")
    create_delivery(status: "sent", subject: "Reset")

    get staff_emails_path, params: { q: "Reset", status: [ "failed" ], record: failed.id }
    assert_response :success
    assert_select "[data-activity-feed] li", count: 1
    assert_select "nav[aria-label='Activity type'] a[href='/emails']", text: "Sent emails"
    assert_select "#record_panel", text: /Net::SMTPFatalError/
    assert_select "#record_panel a[data-command='Open page']"
    assert_select "#record_panel", text: /550 rejected \[email\]/
    assert_select "#record_panel a[data-record-panel-target=close][href=?]", staff_emails_path(q: "Reset", status: [ "failed" ])
  end

  test "last 24 hours filter includes boundary and excludes older mail" do
    travel_to Time.zone.local(2030, 1, 2, 12) do
      sign_in_as platform_users(:staff)
      recent = create_delivery(status: "failed", subject: "Boundary mail", created_at: 24.hours.ago)
      create_delivery(status: "failed", subject: "Old mail", created_at: 24.hours.ago - 1.second)
      get staff_emails_path(status: [ "failed" ], period: "24h")
      assert_response :success
      assert_select "main", text: /Boundary mail/
      assert_select "main", text: /Old mail/, count: 0
      assert_select "a[href=?]", staff_emails_path(status: [ "failed" ], period: "24h", record: recent.id)
      get staff_emails_path(status: [ "failed" ])
      assert_select "main", text: /Old mail/
    end
  end

  private
  def admin_host = "admin.conectar.localhost"

  def create_delivery(**attributes)
    Platform::MailDelivery.create!({
      mailer: "PasswordsMailer#reset",
      subject: "Reset your password",
      to_address: "one@example.com",
      status: "sent"
    }.merge(attributes))
  end
end
