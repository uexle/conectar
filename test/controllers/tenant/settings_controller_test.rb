require "test_helper"

class Tenant::SettingsControllerTest < ActionDispatch::IntegrationTest
  include GoogleTestHelper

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
    get tenant_settings_url(host: tenant_host)

    assert_redirected_to tenant_login_url(host: tenant_host)
  end

  test "shows the sections and updates one scheme" do
    sign_in_tenant
    get tenant_settings_url(host: tenant_host)

    assert_response :success
    assert_select "title", text: "Settings · conectar"
    assert_select "h1", text: "Environment settings"
    assert_select "header p", text: /These apply to everyone in Acme/
    assert_select "header p a[href=?]", tenant_account_path, text: "Account"
    assert_equal %w[#settings-environment #settings-authentication #settings-api], css_select(".xl\\:block nav[aria-label='Settings sections'] a").map { |link| link["href"] }
    assert_select "div.xl\\:hidden nav a[aria-current=page]", text: "Environment"
    assert_select "section#settings-environment:not(.max-xl\\:hidden)"
    assert_select "form#settings-api.max-xl\\:hidden"
    assert_select "#settings-environment input[value=?]", "acme.conectar.localhost"
    assert_select "#settings-environment", text: /Acme/
    assert_select "#settings-api label", text: "Token (JWT)"
    assert_select "#settings-api label", text: "Basic"
    assert_select "input[name=?][checked]", "access[jwt_enabled]"
    assert_select "input[name=?][checked]", "access[basic_enabled]"
    assert_select "#settings-api button[type=submit]", text: "Save API"
    assert_select "aside[aria-label=?]", "About these settings", text: /Who can change/
    assert_select "aside[aria-label=?] a[href=?]", "About these settings", tenant_audit_events_path
    assert_select "aside a[href=?][aria-current=page]", tenant_settings_path, text: /Settings/
    assert_select "nav[aria-label=Breadcrumb]", text: /Settings/

    patch tenant_settings_url(host: tenant_host), params: { access: { jwt_enabled: "0", basic_enabled: "1" } }

    assert_redirected_to tenant_settings_url(host: tenant_host, section: "settings-api")
    follow_redirect!
    assert_select "input[name=?][checked]", "access[jwt_enabled]", count: 0
    assert_select "input[name=?][checked]", "access[basic_enabled]"
    Tenancy::Record.with_tenant("acme") do
      assert_not Organizations::Setting[:access].jwt_enabled
      assert Organizations::Setting[:access].basic_enabled
      assert_equal [ "access.jwt_enabled" ], Organizations::Setting.pluck(:key)
    end
  end

  test "refuses turning both schemes off and hides the item from members" do
    sign_in_tenant
    patch tenant_settings_url(host: tenant_host), params: { access: { jwt_enabled: "0", basic_enabled: "0" } }

    assert_response :unprocessable_content
    assert_select "input[name=?][checked]", "access[jwt_enabled]", count: 0
    assert_select "nav[aria-label=Breadcrumb] [aria-current=page]", text: "Settings"
    assert_select "aside a[data-nav-key=settings][aria-current=page]"
    Tenancy::Record.with_tenant("acme") do
      assert Organizations::Setting[:access].jwt_enabled
      assert Organizations::Setting[:access].basic_enabled
      assert_empty Organizations::Setting.all
    end

    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(
        first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password"
      )
    end
    sign_in_tenant_as "member@example.com"

    get tenant_groups_url(host: tenant_host)
    assert_response :success
    assert_select "aside a[href=?]", tenant_settings_path, count: 0

    get tenant_settings_url(host: tenant_host)
    assert_response :forbidden
  end

  test "settings read shows the card and the item, settings update is needed to save" do
    Tenancy::Record.with_tenant("acme") do
      user = Organizations::User.create!(first_name: "Read", last_name: "Er", email: "reader@example.com", password: "password")
      grant_tenant!(user, "settings", %w[ read ])
    end
    sign_in_tenant_as "reader@example.com"

    get tenant_settings_url(host: tenant_host)
    assert_response :success
    assert_select "aside a[href=?]", tenant_settings_path
    assert_select "input[type=checkbox][name=?][disabled]", "access[jwt_enabled]"
    assert_select "input[type=checkbox][name=?][disabled]", "access[basic_enabled]"
    assert_select "button", text: "Save API", count: 0
    assert_select "a[href=?]", tenant_audit_events_path, count: 0

    patch tenant_settings_url(host: tenant_host), params: { access: { jwt_enabled: "0", basic_enabled: "1" } }
    assert_response :forbidden
    Tenancy::Record.with_tenant("acme") { assert Organizations::Setting[:access].jwt_enabled }
  end

  test "authentication shows Google off by default, unavailable without credentials and saved when on" do
    sign_in_tenant
    get tenant_settings_url(host: tenant_host)

    assert_select "#settings-authentication label", text: "Sign in with Google"
    assert_select "#settings-authentication input[type=checkbox][name=?][disabled]", "authentication[google_enabled]"
    assert_select "#settings-authentication", text: /no credentials configured/
    assert_select "#settings-authentication button[type=submit]", text: "Save authentication"
    assert_not_includes response.body, "test-secret"

    # The disabled switch keeps its value whatever the request says.
    patch tenant_settings_url(host: tenant_host), params: { authentication: { google_enabled: "1" } }
    assert_redirected_to tenant_settings_url(host: tenant_host, section: "settings-authentication")
    Tenancy::Record.with_tenant("acme") do
      assert_not Organizations::Setting[:authentication].google_enabled
      assert_empty Organizations::Setting.all
    end

    configure_google
    get tenant_settings_url(host: tenant_host)
    assert_select "#settings-authentication input[type=checkbox][name=?]:not([disabled]):not([checked])", "authentication[google_enabled]"
    assert_select "#settings-authentication button[type=submit]", text: "Save authentication"

    patch tenant_settings_url(host: tenant_host), params: { authentication: { google_enabled: "1" } }
    assert_redirected_to tenant_settings_url(host: tenant_host, section: "settings-authentication")
    Current.reset
    Tenancy::Record.with_tenant("acme") do
      assert Organizations::Setting[:authentication].google_enabled
      assert_equal [ "authentication.google_enabled" ], Organizations::Setting.pluck(:key)
      assert_equal [ [ "setting.created", "Google", { "value" => [ false, true ] } ] ],
        Organizations::AuditEvent.where(action: "setting.created").pluck(:action, :auditable_label, :diff)
    end
    follow_redirect!
    assert_select "input[name=?][checked]", "authentication[google_enabled]"
    assert_select "input[name=?][checked]", "access[jwt_enabled]"
  end

  test "authentication groups the sign-in methods and the open sign up, with one save" do
    sign_in_tenant
    get tenant_settings_url(host: tenant_host)

    assert_select "#settings-authentication" do
      assert_select "p", text: "Sign in"
      assert_select "p", text: "Sign up"
      assert_select "input[type=checkbox][role=switch][name=?][checked]:not([disabled])", "authentication[password_enabled]"
      assert_select "input[type=checkbox][role=switch][name=?][checked]:not([disabled])", "authentication[email_code_enabled]"
      assert_select "input[type=checkbox][role=switch][name=?]:not([checked])[disabled]", "authentication[google_enabled]"
      assert_select "input[type=checkbox][role=switch][name=?]:not([checked]):not([disabled])", "authentication[sign_up_enabled]"
      assert_select "*", text: /New accounts join the members group/
      assert_select "button[type=submit]", count: 1, text: "Save authentication"
    end

    patch tenant_settings_url(host: tenant_host, section: "settings-authentication"),
      params: { authentication: { password_enabled: "1", email_code_enabled: "0", google_enabled: "0", sign_up_enabled: "1" } }

    assert_redirected_to tenant_settings_url(host: tenant_host, section: "settings-authentication")
    Tenancy::Record.with_tenant("acme") do
      assert_equal({ "authentication.email_code_enabled" => false, "authentication.sign_up_enabled" => true },
        Organizations::Setting.order(:key).pluck(:key, :value).to_h)
      assert_equal [ "Email code", "Sign up" ], Organizations::AuditEvent.where(action: "setting.created").order(:id).pluck(:auditable_label)
    end
  end

  test "authentication refuses every method off and an owner left out, with the message in the section" do
    sign_in_tenant

    patch tenant_settings_url(host: tenant_host, section: "settings-authentication"),
      params: { authentication: { password_enabled: "0", email_code_enabled: "0", sign_up_enabled: "0" } }
    assert_response :unprocessable_content
    assert_select "nav a[aria-current=page]", text: "Authentication"
    assert_select "#toasts [data-flash=alert]", text: /Keep at least one sign-in method on/
    assert_select "#settings-authentication [role=note], #settings-authentication [role=alert]", count: 0
    assert_select "input[name=?]:not([checked])", "authentication[password_enabled]"

    Tenancy::Record.with_tenant("acme") { Organizations::User.find_by!(email: platform_users(:one).email).update_column(:password_digest, nil) }
    with_mail_unconfigured do
      patch tenant_settings_url(host: tenant_host, section: "settings-authentication"), params: { authentication: { password_enabled: "1" } }
    end
    assert_response :unprocessable_content
    assert_select "#toasts [data-flash=alert]", text: /An owner of this environment would have no way to sign in/
    assert_select "#settings-authentication [role=note], #settings-authentication [role=alert]", count: 0
    Tenancy::Record.with_tenant("acme") { assert_empty Organizations::Setting.all }
  end

  test "without mail the code switch is locked with its reason, and sign up too unless Google can take it" do
    sign_in_tenant
    Tenancy::Record.with_tenant("acme") { assert Organizations::Setting[:authentication].update(sign_up_enabled: true) }

    with_mail_unconfigured do
      get tenant_settings_url(host: tenant_host)
      assert_select "input[name=?][disabled][checked]", "authentication[email_code_enabled]"
      assert_select "#settings-authentication", text: /Email is not configured in this installation/
      assert_select "input[name=?][disabled][checked]", "authentication[sign_up_enabled]"
      assert_select "#settings-authentication", text: /Sign up needs email or Google configured/

      patch tenant_settings_url(host: tenant_host, section: "settings-authentication"),
        params: { authentication: { password_enabled: "1", email_code_enabled: "0", sign_up_enabled: "0" } }
      assert_redirected_to tenant_settings_url(host: tenant_host, section: "settings-authentication")
      Tenancy::Record.with_tenant("acme") do
        assert Organizations::Setting[:authentication].email_code_enabled
        assert Organizations::Setting[:authentication].sign_up_enabled
      end

      configure_google
      get tenant_settings_url(host: tenant_host)
      assert_select "input[name=?]:not([disabled])", "authentication[sign_up_enabled]"
    end
  end

  test "authentication read-only person sees it locked and cannot save" do
    configure_google
    Tenancy::Record.with_tenant("acme") do
      user = Organizations::User.create!(first_name: "Read", last_name: "Er", email: "reader@example.com", password: "password")
      grant_tenant!(user, "settings", %w[ read ])
    end
    sign_in_tenant_as "reader@example.com"

    get tenant_settings_url(host: tenant_host)
    %w[ password_enabled email_code_enabled google_enabled sign_up_enabled ].each do |key|
      assert_select "input[type=checkbox][name=?][disabled]", "authentication[#{key}]"
    end
    assert_select "button", text: "Save authentication", count: 0

    patch tenant_settings_url(host: tenant_host), params: { authentication: { google_enabled: "1", sign_up_enabled: "1", password_enabled: "0" } }
    assert_response :forbidden
    Tenancy::Record.with_tenant("acme") do
      assert_not Organizations::Setting[:authentication].google_enabled
      assert_empty Organizations::Setting.all
    end
  end

  test "another environment keeps its own sign-in, sign up and Google choices" do
    configure_google
    provision_organization(platform_users(:two), "other")
    sign_in_tenant
    patch tenant_settings_url(host: tenant_host, section: "settings-authentication"),
      params: { authentication: { password_enabled: "0", email_code_enabled: "1", google_enabled: "1", sign_up_enabled: "1" } }
    assert_redirected_to tenant_settings_url(host: tenant_host, section: "settings-authentication")

    Tenancy::Record.with_tenant("other") do
      section = Organizations::Setting[:authentication]
      assert_equal [ true, true, false, false ], section.attributes.values_at("password_enabled", "email_code_enabled", "google_enabled", "sign_up_enabled")
      assert_empty Organizations::Setting.all
    end
    host! "other.conectar.localhost"
    get "/login"
    assert_select "input[name=password]"
    assert_select "a[href=?]", "/signup", false
    get "/signup"
    assert_response :not_found
  ensure
    destroy_tenant "other"
  end

  test "the test plan shows the use against each limit, with the warning from 80 percent" do
    Tenancy::Record.with_tenant("acme") do
      (4 - Organizations::Project.count).times { |index| Organizations::Project.create!(name: "Project #{index}") }
    end
    sign_in_tenant

    get tenant_settings_url(host: tenant_host)

    assert_select "#settings-environment", text: /Test plan/
    assert_select "progress[aria-label=Projects][max='5'][value='4']"
    assert_select "progress[aria-label=Projects][class*=bg-ui-warning]"
    assert_select "#settings-environment", text: /4 of 5/
    assert_select "progress[aria-label=Tables][max='30'][value='0']"
    assert_select "progress[aria-label=Tables]:not([class*=bg-ui-warning])"
    assert_select "#settings-environment", text: /N:N helper tables do not count/
    assert_select "progress[aria-label=People][max='15'][value='1']"
  end

  test "just below 80 percent keeps the accent tone, and the limit itself warns" do
    Tenancy::Record.with_tenant("acme") do
      (3 - Organizations::Project.count).times { |index| Organizations::Project.create!(name: "Project #{index}") }
    end
    sign_in_tenant
    get tenant_settings_url(host: tenant_host)
    assert_select "progress[aria-label=Projects]:not([class*=bg-ui-warning])"

    Tenancy::Record.with_tenant("acme") do
      2.times { |index| Organizations::Project.create!(name: "More #{index}") }
    end
    get tenant_settings_url(host: tenant_host)
    assert_select "progress[aria-label=Projects][value='5'][class*=bg-ui-warning]"
  end

  test "more than the limit, after leaving the standard plan, still draws the page" do
    Tenancy::Record.with_tenant("acme") do
      Platform::Organization.find_by!(slug: "acme").update!(plan: "standard")
      (6 - Organizations::Project.count).times { |index| Organizations::Project.create!(name: "Project #{index}") }
      Platform::Organization.find_by!(slug: "acme").update!(plan: "test")
    end
    sign_in_tenant

    get tenant_settings_url(host: tenant_host)

    assert_response :success
    assert_select "progress[aria-label=Projects][max='5'][value='5']"
    assert_select "#settings-environment", text: /6 of 5/
  end

  test "the standard plan shows the counts with no limit and no bar" do
    Platform::Organization.find_by!(slug: "acme").update!(plan: "standard")
    sign_in_tenant

    get tenant_settings_url(host: tenant_host)

    assert_select "#settings-environment", text: /Standard plan/
    assert_select "#settings-environment dt", text: "Projects"
    assert_select "#settings-environment dt", text: "People"
    assert_select "progress", false
    assert_select "#settings-environment", text: / of \d/, count: 0
  end

  test "the quick test has the token call and, with a readable published model, the collection" do
    sign_in_tenant
    get tenant_settings_url(host: tenant_host)
    assert_select "#settings-api input[value*=?]", "curl -X POST http://#{tenant_host}/api/tokens"
    assert_select "#settings-api input[value*=?]", "Authorization: Bearer", count: 0

    project, model = Tenancy::Record.with_tenant("acme") do
      project = Organizations::Project.order(:id).first
      model = project.models.create!(name: "Note", identifier: "notes")
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      assert model.publish_later
      model.apply_publication!
      [ project, model ]
    end
    get tenant_settings_url(host: tenant_host)
    assert_select "#settings-api input[value*=?]", "/api/projects/#{project.identifier}/#{model.identifier} -H \"Authorization: Bearer …\""
  end

  test "a published model the person cannot read stays out of the quick test" do
    Tenancy::Record.with_tenant("acme") do
      project = Organizations::Project.order(:id).first
      model = project.models.create!(name: "Note", identifier: "notes")
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      assert model.publish_later
      model.apply_publication!
      user = Organizations::User.create!(first_name: "Read", last_name: "Er", email: "reader@example.com", password: "password")
      grant_tenant!(user, "settings", %w[ read ])
    end
    sign_in_tenant_as "reader@example.com"

    get tenant_settings_url(host: tenant_host)

    assert_response :success
    assert_select "#settings-api input[value*=?]", "Authorization: Bearer", count: 0
  end

  test "turning both schemes off is 422 with the toast, the error and what was chosen" do
    sign_in_tenant

    get tenant_settings_url(host: tenant_host)
    assert_select "form#settings-api[action=?]", tenant_settings_path(section: "settings-api")
    patch tenant_settings_url(host: tenant_host, section: "settings-api"), params: { access: { jwt_enabled: "0", basic_enabled: "0" } }

    assert_response :unprocessable_content
    # A narrow screen stays on the API tab, where the error is.
    assert_select "nav a[aria-current=page]", text: "API"
    assert_select "form#settings-api:not(.max-xl\\:hidden)"
    assert_select "#toasts [data-flash=alert]", count: 0
    assert_select "input[type=checkbox][name=?][checked]", "access[jwt_enabled]", count: 0
    assert_select "input[type=checkbox][name=?][checked]", "access[basic_enabled]", count: 0
    assert_select "#settings-api input[name=?][aria-invalid=true][aria-describedby~=?]", "access[basic_enabled]", "access_basic_enabled-error"
    assert_select "#settings-api [id$=-error]", count: 1, text: /Keep at least one/
  end

  test "google refused as unavailable shows the error on its switch only, with no toast" do
    configure_google
    sign_in_tenant
    # Configured when the page loads, gone by the time the form is checked.
    original = Authentication::ExternalProvider.method(:configured?)
    calls = 0
    Authentication::ExternalProvider.define_singleton_method(:configured?) { (calls += 1) == 1 }
    begin
      patch tenant_settings_url(host: tenant_host, section: "settings-authentication"), params: { authentication: { google_enabled: "1" } }
    ensure
      Authentication::ExternalProvider.define_singleton_method(:configured?, original)
    end

    assert_response :unprocessable_content
    assert_select "#toasts [data-flash=alert]", count: 0
    assert_select "#settings-authentication input[name=?][aria-invalid=true]", "authentication[google_enabled]"
    assert_select "#settings-authentication [id$=-error]", count: 1
  end

  test "api read alone no longer opens settings" do
    Tenancy::Record.with_tenant("acme") do
      user = Organizations::User.create!(first_name: "Api", last_name: "Reader", email: "api@example.com", password: "password")
      grant_api!(user, %w[ read ])
    end
    sign_in_tenant_as "api@example.com"

    get tenant_settings_url(host: tenant_host)
    assert_response :forbidden
  end

  test "does not serve tenant settings on the apex" do
    get "http://conectar.localhost/settings"

    assert_response :not_found
  end

  private
  def tenant_host = "acme.conectar.localhost"

  def sign_in_tenant
    sign_in_tenant_as platform_users(:one).email
  end

  def sign_in_tenant_as(email)
    delete tenant_logout_url(host: tenant_host)
    post tenant_login_url(host: tenant_host), params: { email:, password: "password" }
  end
end
