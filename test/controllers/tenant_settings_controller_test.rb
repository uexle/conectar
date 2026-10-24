require "test_helper"

class TenantSettingsControllerTest < ActionDispatch::IntegrationTest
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

  test "shows the access card and updates one scheme" do
    sign_in_tenant
    get tenant_settings_url(host: tenant_host)

    assert_response :success
    assert_select "title", text: "Settings · conectar"
    assert_select "h1", false
    assert_select "h2", text: "API access"
    assert_select "ul label", text: "JWT"
    assert_select "ul label", text: "HTTP Basic"
    assert_select "input[name=?][checked]", "access[jwt_enabled]"
    assert_select "input[name=?][checked]", "access[basic_enabled]"
    assert_select ".btn-primary", false
    assert_select "aside a[href=?][aria-current=page]", tenant_settings_path, text: /Settings/
    assert_select "nav[aria-label=Breadcrumb]", text: /Settings/

    patch tenant_settings_url(host: tenant_host), params: { access: { jwt_enabled: "0", basic_enabled: "1" } }

    assert_redirected_to tenant_settings_url(host: tenant_host)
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
    assert_select "input[name=?]", "access[jwt_enabled]"

    patch tenant_settings_url(host: tenant_host), params: { access: { jwt_enabled: "0", basic_enabled: "1" } }
    assert_response :forbidden
    Tenancy::Record.with_tenant("acme") { assert Organizations::Setting[:access].jwt_enabled }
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
