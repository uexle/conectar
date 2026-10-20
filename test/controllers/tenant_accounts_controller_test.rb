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
    assert_select ".card.card-border.bg-base-200", count: 6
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

  test "a tenant account without a password shows the set form and sets it after a recent authentication" do
    sign_in_tenant
    remove_tenant_password
    get tenant_account_url(host: tenant_host)

    assert_select "#account-password", text: /Set a password/
    assert_select "#account-password input[name=?]", "organizations_user[password_challenge]", false

    patch tenant_account_url(host: tenant_host), params: {
      organizations_user: { password: "new-password", password_confirmation: "new-password" }
    }

    assert_redirected_to tenant_account_url(host: tenant_host)
    Tenancy::Record.with_tenant("acme") { assert tenant_user.authenticate("new-password") }
  end

  test "setting the first tenant password without a recent authentication goes to reauthentication" do
    sign_in_tenant
    remove_tenant_password
    Tenancy::Record.with_tenant("acme") { Organizations::Session.update_all(authenticated_at: 11.minutes.ago) }

    patch tenant_account_url(host: tenant_host), params: {
      organizations_user: { password: "new-password", password_confirmation: "new-password" }
    }

    assert_redirected_to new_tenant_account_reauthentication_url(host: tenant_host, return_to: tenant_account_path)
    Tenancy::Record.with_tenant("acme") { assert_nil tenant_user.password_digest }
  end

  test "a malformed tenant account body is a bad request" do
    sign_in_tenant
    patch tenant_account_url(host: tenant_host), params: { organizations_user: "foo" }
    assert_response :bad_request

    remove_tenant_password
    patch tenant_account_url(host: tenant_host), params: { organizations_user: "foo" }
    assert_response :bad_request
  end

  test "changing a tenant password still asks the current one" do
    sign_in_tenant

    patch tenant_account_url(host: tenant_host), params: {
      organizations_user: { password: "new-password", password_confirmation: "new-password" }
    }

    assert_response :unprocessable_entity
    Tenancy::Record.with_tenant("acme") { assert tenant_user.authenticate("password") }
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
    assert_select "turbo-stream[action=update][target=chrome-nav-flyouts]" do
      assert_select "p", text: "Acesso"
      assert_select "a[href=?]", tenant_users_path, text: "Usuários"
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

  private
  def tenant_host = "acme.conectar.localhost"

  def sign_in_tenant
    post tenant_login_url(host: tenant_host), params: { email: platform_users(:one).email, password: "password" }
  end

  def remove_tenant_password
    Tenancy::Record.with_tenant("acme") { tenant_user.update_column(:password_digest, nil) }
  end

  def tenant_user = Organizations::User.find_by!(email: platform_users(:one).email)

  def seeded_project
    Tenancy::Record.with_tenant("acme") { Organizations::Project.order(:id).first }
  end
end
