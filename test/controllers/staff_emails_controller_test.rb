require "test_helper"

class StaffEmailsControllerTest < ActionDispatch::IntegrationTest
  setup { host! "admin.conectar.localhost" }

  test "requires authentication" do
    get staff_emails_url

    assert_redirected_to staff_login_url(host: "admin.conectar.localhost")
  end

  test "lists the control plane deliveries with status, recipient, subject and mailer" do
    sign_in_as platform_users(:staff)
    create_delivery(to_address: "ana@example.com", subject: "Reset your password")
    create_delivery(to_address: "bob@example.com", subject: "Welcome", mailer: "AuthMailer#code", status: "failed",
      error_class: "Net::SMTPFatalError", error_message: "550 rejected [email]")

    get staff_emails_url

    assert_response :success
    assert_select "title", text: "Emails · conectar"
    assert_select "turbo-frame#staff-emails"
    assert_select "aside a[data-nav-key=activity][aria-current=page]", text: /Activity/
    assert_select "thead th", text: "Date"
    assert_select "thead th", text: "Status"
    assert_select "thead th", text: "Recipient"
    assert_select "thead th", text: "Subject"
    assert_select "thead th", text: "Mailer"
    assert_select "td", text: "ana@example.com"
    assert_select "td", text: "PasswordsMailer#reset"
    assert_select "span.badge-success", text: "Sent"
    assert_select "span.badge-error", text: "Failed"
    assert_select "tbody tr:first-child td", text: "bob@example.com"
    assert_select "a", text: /New/, count: 0
    assert_select "th[aria-label=?]", "Actions", false
    assert_select "[data-listing-row-url-value=?]", staff_email_path(Platform::MailDelivery.find_by!(to_address: "bob@example.com"))
    assert_select "footer p", text: "2 results found"
  end

  test "filters by status and searches recipient, subject and mailer" do
    sign_in_as platform_users(:staff)
    create_delivery(to_address: "ana@example.com")
    create_delivery(to_address: "bob@example.com", subject: "Your code", mailer: "AuthMailer#code", status: "failed")

    get staff_emails_url(host: admin_host), params: { filter: "failed" }
    assert_select "td", text: "bob@example.com"
    assert_select "td", text: "ana@example.com", count: 0

    get staff_emails_url(host: admin_host), params: { q: "ana@" }
    assert_select "td", text: "ana@example.com"
    assert_select "td", text: "bob@example.com", count: 0

    get staff_emails_url(host: admin_host), params: { q: "Your code" }
    assert_select "td", text: "bob@example.com"
    assert_select "td", text: "ana@example.com", count: 0

    get staff_emails_url(host: admin_host), params: { q: "AuthMailer" }
    assert_select "td", text: "bob@example.com"
    assert_select "td", text: "ana@example.com", count: 0
  end

  test "shows a sent delivery without error fields" do
    sign_in_as platform_users(:staff)
    delivery = create_delivery(to_address: "ana@example.com")

    get staff_email_url(delivery)

    assert_response :success
    assert_select "main h2", text: "Email #{delivery.id}"
    assert_select "main", text: /ana@example.com/
    assert_select "main span.badge-success", text: "Sent"
    assert_select "main span.label", text: "Error message", count: 0
    assert_select "header nav[aria-label=Breadcrumb] a", text: "Emails"
    assert_select "main a", text: "Edit", count: 0
    assert_select "main button", text: "Delete", count: 0
  end

  test "shows the error of a failed delivery" do
    sign_in_as platform_users(:staff)
    delivery = create_delivery(status: "failed", error_class: "Net::SMTPFatalError", error_message: "550 rejected [email]")

    get staff_email_url(delivery)

    assert_response :success
    assert_select "main span.badge-error", text: "Failed"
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
    get staff_emails_url
    assert_response :forbidden
    get staff_email_url(delivery, host: admin_host)
    assert_response :forbidden
    assert_select "aside#app-shell-sidebar"
    assert_select "main", count: 1
    assert_select "header nav[aria-label=Breadcrumb] a", false
    assert_select "header nav[aria-label=Breadcrumb] [aria-current=page]", text: "Not allowed"
    assert_select "main h1", text: "Not allowed"
    assert_select "main a[href=?]", staff_root_path, text: "Back to start"

    get staff_root_url(host: admin_host)
    assert_select "aside a[href=?]", staff_emails_path, count: 0
  end

  test "rejects a signed-in portal user" do
    sign_in_as platform_users(:one)
    get staff_emails_url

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

    get staff_emails_url

    assert_select "td", text: "tenant-only@example.com", count: 0
  ensure
    destroy_tenant "emailsa"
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
