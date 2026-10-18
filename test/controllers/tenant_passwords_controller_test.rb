require "test_helper"

class TenantPasswordsControllerTest < ActionDispatch::IntegrationTest
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    host! "acme.conectar.localhost"
    @tenant_user = Tenancy::Record.with_tenant("acme") do
      Organizations::User.find_by!(email: platform_users(:one).email)
    end
  end

  teardown do
    sign_out
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "new" do
    get new_tenant_password_url

    assert_response :success
    assert_select "title", text: "Reset your password · conectar"
    assert_select "form[action=?]", tenant_password_path
    assert_select "a[href=?]", tenant_login_path, text: "Log in"
  end

  test "create sends a reset link on the tenant host" do
    perform_enqueued_jobs do
      post tenant_password_url, params: { email: @tenant_user.email }
    end

    assert_redirected_to new_tenant_password_url(host: "acme.conectar.localhost")
    mail = ActionMailer::Base.deliveries.last
    assert_equal [ @tenant_user.email ], mail.to
    assert_match %r{acme\.conectar\.localhost/password/.+/edit}, mail.body.encoded
  end

  test "create for an unknown user sends no mail" do
    post tenant_password_url, params: { email: "missing-user@example.com" }

    assert_enqueued_emails 0
    assert_redirected_to new_tenant_password_url(host: "acme.conectar.localhost")
  end

  test "update" do
    token = Tenancy::Record.with_tenant("acme") { @tenant_user.password_reset_token }

    put update_tenant_password_url(token), params: { password: "new", password_confirmation: "new" }

    assert_redirected_to tenant_login_url(host: "acme.conectar.localhost")
    Tenancy::Record.with_tenant("acme") do
      assert @tenant_user.reload.authenticate("new")
    end
  end

  test "update verifies the tenant email only" do
    token = Tenancy::Record.with_tenant("acme") { @tenant_user.password_reset_token }

    put update_tenant_password_url(token), params: { password: "new", password_confirmation: "new" }

    Tenancy::Record.with_tenant("acme") { assert_predicate @tenant_user.reload, :email_verified? }
    assert_not_predicate platform_users(:one).reload, :email_verified?
  end

  test "redirects an authenticated user to the tenant home" do
    post tenant_login_url, params: { email: @tenant_user.email, password: "password" }

    get new_tenant_password_url(host: "acme.conectar.localhost")

    assert_redirected_to tenant_root_url(host: "acme.conectar.localhost")
  end
end
