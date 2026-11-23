require "test_helper"

class Tenant::AccountsControllerTest < ActionDispatch::IntegrationTest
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

  test "below sm the sections are tabs: ?section= picks the one shown, the others hide there, the rail becomes a note" do
    sign_in_tenant
    get tenant_account_url(host: tenant_host, section: "account-security")

    assert_select "div.xl\\:hidden nav[aria-label='Account sections'] a", count: 5
    assert_select "div.xl\\:hidden nav a[aria-current=page][href=?]", "/account?section=account-security", text: "Security"
    assert_select "section#account-security:not(.max-xl\\:hidden)"
    assert_select "form#account-profile.max-xl\\:hidden"
    %w[account-groups account-preferences account-sessions].each { |id| assert_select "section##{id}.max-xl\\:hidden" }
    assert_select "p.xl\\:hidden", text: /in Acme\. The portal one is another/
    # The rail's word on expiry rides inside the sessions section, so it hides with its tab.
    assert_select "section#account-sessions.max-xl\\:hidden header span.xl\\:hidden", text: /expire after 7 days/

    get tenant_account_url(host: tenant_host, section: "account-sessions")
    assert_select "section#account-sessions:not(.max-xl\\:hidden) header span.xl\\:hidden", text: /expire after 7 days/
  end

  test "shows the account form when signed in" do
    sign_in_tenant
    owners_id = Tenancy::Record.with_tenant("acme") { Organizations::Group.find_by!(identifier: "owners").id }
    get tenant_account_url(host: tenant_host)

    assert_response :success
    assert_select "title", text: "Account · conectar"
    assert_select "h1", text: "One User"
    assert_select "header p", text: "one@example.com in Acme"
    assert_equal %w[#account-profile #account-groups #account-preferences #account-security #account-sessions], css_select(".xl\\:block nav[aria-label='Account sections'] a").map { |link| link["href"] }
    assert_select "form[action=?]", tenant_account_path, count: 6
    assert_select "#account-google", false
    assert_select "aside[aria-label=?]", "About this account", text: /in Acme\. The portal one is another/
    assert_select "input[name=?][value=?]", "organizations_user[first_name]", "One"
    assert_select "input[name=?]", "organizations_user[email]", false
    assert_select "#account-email", text: /one@example\.com/
    assert_select "input[type=radio][name=?]", "organizations_user[locale]", count: 2
    assert_select "input[type=radio][name=?]", "organizations_user[appearance]", count: 3
    assert_select "input[type=radio][name=?]", "organizations_user[grid_density]", count: 3
    assert_select "input[type=radio][name=?][value=true][checked]", "organizations_user[keyboard_shortcuts]"
    assert_select "input[type=radio][name=?][value=false]:not([checked])", "organizations_user[keyboard_shortcuts]"
    assert_select "#account-preferences", text: /Keyboard shortcuts.*Off, single-letter keys do nothing/m
    # Who has the api permission copies the account's API address from the header.
    assert_select "header [data-clipboard-text-value=?] button[data-command-shortcut=C]", "http://#{tenant_host}/api/account"
    assert_select "h2", text: "Groups"
    assert_select "a[href=?]", tenant_group_path(id: owners_id), text: "Owners"
    assert_select "aside [role=menu][aria-label=Account] a[href=?]", tenant_account_path, text: /Account/
    assert_select "aside a[href=?]", tenant_root_path, text: /Home/
    assert_select "aside a[href=?]", tenant_projects_path, text: /Projects/
    assert_select "aside a[href=?]", organization_path, false
    assert_select "nav[aria-label=Breadcrumb]", text: /Account/
    assert_select "aside [role=menu][aria-label=Account] form[action=?]", tenant_logout_path, text: /Log out/
    assert_select "a[href*=signup]", false
    assert_select "a[href*=dashboard]", false
  end

  test "a tenant account without a password shows the set form and sets it after a recent authentication" do
    sign_in_tenant
    remove_tenant_password
    get tenant_account_url(host: tenant_host)

    assert_select "#account-password", text: /Set password/
    assert_select "#account-password input[name=?]", "organizations_user[password_challenge]", false

    patch tenant_account_url(host: tenant_host), params: {
      organizations_user: { password: "new-password", password_confirmation: "new-password" }
    }

    assert_redirected_to tenant_account_url(host: tenant_host, section: "account-security", anchor: "account-security")
    Tenancy::Record.with_tenant("acme") { assert tenant_user.authenticate("new-password") }
  end

  test "setting the first tenant password without a recent authentication goes to reauthentication" do
    sign_in_tenant
    remove_tenant_password
    Tenancy::Record.with_tenant("acme") { Organizations::Session.update_all(authenticated_at: 11.minutes.ago) }

    patch tenant_account_url(host: tenant_host), params: {
      organizations_user: { password: "new-password", password_confirmation: "new-password" }
    }

    assert_redirected_to new_tenant_account_reauthentication_url(host: tenant_host, return_to: tenant_account_path(section: "account-security", anchor: "account-security"), reason: :set_password)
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

  test "without groups the section keeps its place with one line of text" do
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "No", last_name: "Group", email: "nogroup@example.com", password: "password", skip_default_group: true)
    end
    post tenant_login_url(host: tenant_host), params: { email: "nogroup@example.com", password: "password" }

    get tenant_account_url(host: tenant_host)

    assert_select "#account-groups", text: /You do not belong to any group yet/
    assert_select "#account-groups a", false
  end

  test "reloads the page after saving the name" do
    sign_in_tenant

    patch tenant_account_url(host: tenant_host), params: {
      organizations_user: { first_name: "Ada", last_name: "Lovelace" }
    }, as: :turbo_stream

    assert_redirected_to tenant_account_url(host: tenant_host, section: "account-profile", anchor: "account-profile")
    Tenancy::Record.with_tenant("acme") do
      assert_equal "Ada", Organizations::User.find_by!(email: platform_users(:one).email).first_name
    end
  end

  test "a rejected profile shows the error on the field and not in the toast" do
    sign_in_tenant

    patch tenant_account_url(host: tenant_host), params: { organizations_user: { first_name: "", last_name: "Kept" } }, as: :turbo_stream

    assert_response :unprocessable_entity
    assert_select "turbo-stream[action=update][target=toasts] [data-flash=alert]", count: 0
    assert_select "turbo-stream[target=account-profile] input[name=?][aria-invalid=true][aria-describedby~=organizations_user_first_name-error]", "organizations_user[first_name]"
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

  test "refreshes the page in the new language with morph and preserved scroll" do
    sign_in_tenant

    patch tenant_account_url(host: tenant_host), params: {
      organizations_user: { locale: "pt-BR" }
    }, as: :turbo_stream

    assert_response :success
    assert_select "turbo-stream[action=refresh][method=morph][scroll=preserve]:not([request-id])"
    get tenant_account_url(host: tenant_host)
    assert_select "html[lang=?]", "pt-BR"
    assert_select "aside a[href=?]", tenant_account_path, text: /Conta/
    assert_select "#account-preferences", text: /Idioma/
  end

  test "updates appearance in place over turbo stream" do
    sign_in_tenant

    patch tenant_account_url(host: tenant_host), params: {
      organizations_user: { appearance: "light" }
    }, as: :turbo_stream

    assert_response :success
    assert_select "turbo-stream[action=set_document_theme][theme=?]", "conectar"
  end

  test "keyboard shortcuts off: saved on the environment's account, and the next page has no single key" do
    sign_in_tenant

    patch tenant_account_url(host: tenant_host), params: { organizations_user: { keyboard_shortcuts: "false" } }, as: :turbo_stream

    assert_response :success
    assert_select "turbo-stream[action=refresh][method=morph][scroll=preserve]:not([request-id])"
    assert_equal false, Tenancy::Record.with_tenant("acme") { tenant_user.keyboard_shortcuts }
    assert platform_users(:one).reload.keyboard_shortcuts, "the portal account keeps its own"

    get tenant_root_url(host: tenant_host)
    assert_response :success
    assert_no_match "keyboard#press", css_select("[data-controller~=keyboard]").first["data-action"]
    assert_select "[aria-keyshortcuts]:not([aria-keyshortcuts^='Meta+K'])", false
    assert_select "[aria-keyshortcuts='Meta+K Control+K']", minimum: 1
    assert_select "[data-command-shortcut], [data-go-key], [data-go-hint]", false
    assert_select "[data-command='New project']", minimum: 1
    assert_equal [ "⌘ K" ], css_select("aside[aria-label] li kbd").map(&:text).uniq

    get tenant_account_url(host: tenant_host)
    assert_select "input[type=radio][name=?][value=false][checked]", "organizations_user[keyboard_shortcuts]"
    assert_equal [ "⌘ K", "⌘ S", "Esc" ], css_select("aside[aria-label] li kbd").map(&:text)
    assert_select "header button[data-command='Copy the API address']:not([aria-keyshortcuts])"
  end

  test "keyboard shortcuts take only on or off" do
    sign_in_tenant

    patch tenant_account_url(host: tenant_host), params: { organizations_user: { keyboard_shortcuts: "maybe" } }, as: :turbo_stream

    assert_response :unprocessable_entity
    assert_select "turbo-stream[action=replace][target=account-preferences] [role=radiogroup][aria-invalid=true]"
    assert Tenancy::Record.with_tenant("acme") { tenant_user.keyboard_shortcuts }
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

    assert_select "#account-email", text: /Not verified/
    assert_select "#account-email", text: /one@example\.com/
    assert_select "#account-email-code form[action=?]", tenant_account_email_code_path, count: 2
    assert_select "#account-email-code input[name=code][autocomplete=one-time-code]"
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
end
