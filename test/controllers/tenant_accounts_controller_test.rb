require "test_helper"

class TenantAccountsControllerTest < ActionDispatch::IntegrationTest
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    host! tenant_host
  end

  teardown do
    sign_out
    destroy_tenant "acme"
    Platform::Organization.delete_all
    Platform::EmailCode.delete_all
  end

  test "requires authentication" do
    get tenant_account_url(host: tenant_host)

    assert_redirected_to tenant_login_url(host: tenant_host)
  end

  test "shows the account form when signed in" do
    sign_in_tenant
    owners_id = Tenancy::Record.with_tenant("acme") { Organizations::Group.find_by!(identifier: "owners").id }
    get tenant_account_url(host: tenant_host)

    assert_response :success
    assert_select "title", text: "Account · conectar"
    assert_select "h1", false
    assert_select ".card.card-border.bg-base-200", count: 5
    assert_select "form[action=?]", tenant_account_path, count: 3
    assert_select ".join", false
    assert_select "form[action=?] button[type=submit]", tenant_account_path, count: 1
    assert_select "input[name=?][value=?]", "organizations_user[first_name]", "One"
    assert_select "input[name=?]", "organizations_user[email]", false
    assert_select "#account-settings .input", text: "one@example.com"
    assert_select "select[name=?]", "organizations_user[locale]"
    assert_select "select[name=?]", "organizations_user[appearance]"
    assert_select "h2", text: "Groups"
    assert_select "a[href=?]", tenant_group_path(id: owners_id), text: "Owners"
    assert_select "aside a[href=?][aria-current=page]", tenant_account_path, text: /Account/
    assert_select "aside a[href=?]", tenant_project_path(seeded_project), text: /Home/
    assert_select "aside a[href=?]", tenant_projects_path, text: /Projects/
    assert_select "aside a[href=?]", organization_path, false
    assert_select ".breadcrumbs a[href=?]", tenant_project_path(seeded_project)
    assert_select ".breadcrumbs", text: /Account/
    assert_select "form[action=?] button[aria-label=?]", tenant_logout_path, "Log out"
    assert_select "a[href*=signup]", false
    assert_select "a[href*=dashboard]", false
  end

  test "refuses to set the first password for a tenant account without one" do
    sign_in_tenant
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.find_by!(email: platform_users(:one).email).update_column(:password_digest, nil)
    end

    patch tenant_account_url(host: tenant_host), params: {
      organizations_user: { password: "new-password", password_confirmation: "new-password", password_challenge: "" }
    }

    assert_response :unprocessable_entity
    Tenancy::Record.with_tenant("acme") do
      assert_nil Organizations::User.find_by!(email: platform_users(:one).email).password_digest
    end
  end

  test "updates the name in place over turbo stream" do
    sign_in_tenant

    patch tenant_account_url(host: tenant_host), params: {
      organizations_user: { first_name: "Ada", last_name: "Lovelace" }
    }, as: :turbo_stream

    assert_response :success
    assert_select "turbo-stream[action=update][target=chrome-account-name]", text: "Ada Lovelace"
    Tenancy::Record.with_tenant("acme") do
      assert_equal "Ada", Organizations::User.find_by!(email: platform_users(:one).email).first_name
    end
  end

  test "ignores a forged email next to the name" do
    sign_in_tenant

    patch tenant_account_url(host: tenant_host), params: {
      organizations_user: { first_name: "Ada", email: "ada@example.com" }
    }

    assert_response :redirect
    Tenancy::Record.with_tenant("acme") do
      user = Organizations::User.find_by!(email: platform_users(:one).email)
      assert_equal "Ada", user.first_name
      assert_equal "one@example.com", user.email
    end
  end

  test "updates the locale in place over turbo stream" do
    sign_in_tenant

    patch tenant_account_url(host: tenant_host), params: {
      organizations_user: { locale: "pt-BR" }
    }, as: :turbo_stream

    assert_response :success
    assert_select "turbo-stream[action=set_document_lang][lang=?]", "pt-BR"
    assert_select "turbo-stream[action=update][target=chrome-nav-items]" do
      assert_select "a[href=?]", tenant_account_path, text: /Conta/
    end
    assert_select "turbo-stream[action=replace][target=account-settings]" do
      assert_select "label", text: "Idioma"
    end
  end

  test "updates appearance in place over turbo stream" do
    sign_in_tenant

    patch tenant_account_url(host: tenant_host), params: {
      organizations_user: { appearance: "light" }
    }, as: :turbo_stream

    assert_response :success
    assert_select "turbo-stream[action=set_document_theme][theme=?]", "conectar"
    assert_select "turbo-stream[action=replace][target=chrome-sidebar-lockup]" do
      assert_select "a[href=?]", tenant_project_path(seeded_project)
    end
    assert_select "turbo-stream[action=replace][target=chrome-navbar-lockup]" do
      assert_select "a[href=?]", tenant_project_path(seeded_project)
    end
  end

  test "does not accept a portal session on the tenant host" do
    host! "conectar.localhost"
    sign_in_as platform_users(:one)

    get tenant_account_url(host: tenant_host)

    assert_redirected_to tenant_login_url(host: tenant_host)
  end

  test "does not serve the tenant account on the apex" do
    get "http://conectar.localhost/account"

    assert_response :not_found
  end

  test "shows the email card unverified with the code forms" do
    sign_in_tenant
    get tenant_account_url(host: tenant_host)

    assert_select "#account-email .badge", text: "Not verified"
    assert_select "#account-email .input", text: "one@example.com"
    assert_select "#account-email form[action=?]", tenant_account_email_code_path, count: 2
    assert_select "#account-email input[name=code][autocomplete=one-time-code]"
  end

  test "hides the card and refuses the endpoints without configured mail" do
    sign_in_tenant

    with_mail_unconfigured do
      get tenant_account_url(host: tenant_host)
      assert_select "#account-email", false
      assert_select "#account-settings .input", text: "one@example.com"

      post tenant_account_email_code_url(host: tenant_host)
      assert_response :not_found
    end
  end

  test "sends a code that verifies the tenant email once" do
    sign_in_tenant

    perform_enqueued_jobs { post tenant_account_email_code_url(host: tenant_host) }
    assert_redirected_to tenant_account_url(host: tenant_host)
    mail = ActionMailer::Base.deliveries.last
    assert_equal [ platform_users(:one).email ], mail.to
    assert_no_match(/\d{6}/, mail.subject)
    code = delivered_code

    patch tenant_account_email_code_url(host: tenant_host), params: { code: }
    assert_redirected_to tenant_account_url(host: tenant_host)
    follow_redirect!
    assert_select ".toast [data-flash=notice]", /Email verified/
    assert_select "#account-email .badge", text: "Verified"
    Tenancy::Record.with_tenant("acme") do
      assert_predicate tenant_user, :email_verified?
      assert_not_nil Organizations::EmailCode.last.consumed_at
    end
    assert_not_predicate platform_users(:one).reload, :email_verified?
  end

  test "a wrong code counts an attempt and does not verify" do
    sign_in_tenant
    code = Tenancy::Record.with_tenant("acme") { tenant_user.issue_email_code(purpose: :verify_email) }
    wrong = code == "000000" ? "000001" : "000000"

    patch tenant_account_email_code_url(host: tenant_host), params: { code: wrong }

    follow_redirect!
    assert_select ".toast [data-flash=alert]", /invalid or has expired/
    Tenancy::Record.with_tenant("acme") do
      assert_not_predicate tenant_user, :email_verified?
      assert_equal 1, Organizations::EmailCode.last.attempts
    end
  end

  test "a portal code does not verify the tenant email" do
    sign_in_tenant
    code = Platform::EmailCode.issue(platform_users(:one), purpose: :verify_email)

    patch tenant_account_email_code_url(host: tenant_host), params: { code: }

    Tenancy::Record.with_tenant("acme") { assert_not_predicate tenant_user, :email_verified? }
  end

  test "the cooldown blocks a second request within a minute" do
    with_rate_limit_cache do
      sign_in_tenant

      assert_enqueued_emails(1) { post tenant_account_email_code_url(host: tenant_host) }
      assert_no_enqueued_emails { post tenant_account_email_code_url(host: tenant_host) }
      follow_redirect!
      assert_select ".toast [data-flash=alert]", /Try again later/
    end
  end

  test "does not accept a portal session on the email code endpoints" do
    host! "conectar.localhost"
    sign_in_as platform_users(:one)

    post tenant_account_email_code_url(host: tenant_host)
    assert_redirected_to tenant_login_url(host: tenant_host)
    patch tenant_account_email_code_url(host: tenant_host), params: { code: "123456" }
    assert_redirected_to tenant_login_url(host: tenant_host)
  end

  private
  def tenant_host = "acme.conectar.localhost"

  def sign_in_tenant
    post tenant_login_url(host: tenant_host), params: { email: platform_users(:one).email, password: "password" }
  end

  def tenant_user = Organizations::User.find_by!(email: platform_users(:one).email)

  def seeded_project
    Tenancy::Record.with_tenant("acme") { Organizations::Project.order(:id).first }
  end
end
