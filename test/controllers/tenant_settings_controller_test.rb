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
    assert_select "input[name=?][checked]", "access_setting[jwt_enabled]"
    assert_select "input[name=?][checked]", "access_setting[basic_enabled]"
    assert_select ".btn-primary", false
    assert_select "aside a[href=?][aria-current=page]", tenant_settings_path, text: /Settings/
    assert_select ".breadcrumbs", text: /Settings/

    patch tenant_settings_url(host: tenant_host), params: {
      access_setting: { jwt_enabled: "0", basic_enabled: "1" }
    }

    assert_redirected_to tenant_settings_url(host: tenant_host)
    follow_redirect!
    assert_select "input[name=?][checked]", "access_setting[jwt_enabled]", count: 0
    assert_select "input[name=?][checked]", "access_setting[basic_enabled]"
    Tenancy::Record.with_tenant("acme") do
      setting = Access::Setting.current
      assert_not setting.jwt_enabled?
      assert setting.basic_enabled?
    end
  end

  test "refuses turning both schemes off and hides the item from members" do
    sign_in_tenant
    patch tenant_settings_url(host: tenant_host), params: {
      access_setting: { jwt_enabled: "0", basic_enabled: "0" }
    }

    assert_response :unprocessable_content
    Tenancy::Record.with_tenant("acme") do
      setting = Access::Setting.current
      assert setting.jwt_enabled?
      assert setting.basic_enabled?
    end

    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(
        first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password"
      )
    end
    delete tenant_logout_url(host: tenant_host)
    post tenant_login_url(host: tenant_host), params: { email: "member@example.com", password: "password" }

    get tenant_groups_url(host: tenant_host)
    assert_response :success
    assert_select "aside a[href=?]", tenant_settings_path, count: 0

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
    post tenant_login_url(host: tenant_host), params: { email: platform_users(:one).email, password: "password" }
  end
end
