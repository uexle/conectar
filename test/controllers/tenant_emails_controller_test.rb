require "test_helper"

class TenantEmailsControllerTest < ActionDispatch::IntegrationTest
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

  test "lists the tenant deliveries for an owner" do
    create_delivery("acme", to_address: "ana@example.com", subject: "Reset your password")
    create_delivery("acme", to_address: "bob@example.com", subject: "Your code", mailer: "AuthMailer#code", status: "failed",
      error_class: "Net::SMTPFatalError", error_message: "550 rejected [email]")
    sign_in_tenant "acme", platform_users(:one)

    get tenant_emails_url(host: host_for("acme"))

    assert_response :success
    assert_select "title", text: "Emails · conectar"
    assert_select "turbo-frame#tenant-emails"
    assert_select "aside a[href=?][aria-current=page]", tenant_emails_path, text: /Emails/
    assert_select "thead th", text: "Recipient"
    assert_select "td", text: "ana@example.com"
    assert_select "span.badge-success", text: "Sent"
    assert_select "span.badge-error", text: "Failed"
    assert_select "a", text: /New/, count: 0
    assert_select "th[aria-label=?]", "Actions", false
    assert_select "footer p", text: "2 results found"

    get tenant_emails_url(host: host_for("acme")), params: { filter: "failed" }
    assert_select "td", text: "bob@example.com"
    assert_select "td", text: "ana@example.com", count: 0

    get tenant_emails_url(host: host_for("acme")), params: { q: "Reset" }
    assert_select "td", text: "ana@example.com"
    assert_select "td", text: "bob@example.com", count: 0
  end

  test "shows the error of a failed delivery" do
    delivery = create_delivery("acme", status: "failed", error_class: "Net::SMTPFatalError", error_message: "550 rejected [email]")
    sign_in_tenant "acme", platform_users(:one)

    get tenant_email_url(delivery, host: host_for("acme"))

    assert_response :success
    assert_select "main h2", text: "Email #{delivery.id}"
    assert_select "main span.badge-error", text: "Failed"
    assert_select "main", text: /Net::SMTPFatalError/
    assert_select "main", text: /550 rejected \[email\]/
    assert_select "nav[aria-label=Breadcrumb] a", text: "Emails"
    assert_select "main a", text: "Edit", count: 0
  end

  test "never lists or opens deliveries of another tenant or of the control plane" do
    create_delivery("acme", to_address: "acme-only@example.com")
    create_delivery("beta", to_address: "beta-only@example.com")
    Platform::MailDelivery.create!(mailer: "PasswordsMailer#reset", to_address: "platform-only@example.com", status: "sent")
    sign_in_tenant "acme", platform_users(:one)

    get tenant_emails_url(host: host_for("acme"))

    assert_select "td", text: "acme-only@example.com"
    assert_select "td", text: "beta-only@example.com", count: 0
    assert_select "td", text: "platform-only@example.com", count: 0

    # Only beta has a second row: its id does not exist in acme.
    foreign = create_delivery("beta", to_address: "beta-second@example.com")
    get tenant_email_url(foreign, host: host_for("acme"))
    assert_response :not_found

    sign_out
    sign_in_tenant "beta", platform_users(:two)
    get tenant_emails_url(host: host_for("beta"))
    assert_select "td", text: "beta-only@example.com"
    assert_select "td", text: "acme-only@example.com", count: 0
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
