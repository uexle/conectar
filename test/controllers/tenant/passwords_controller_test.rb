require "test_helper"

class Tenant::PasswordsControllerTest < ActionDispatch::IntegrationTest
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
    destroy_tenant "acme", "other"
    Platform::Organization.delete_all
  end

  test "new" do
    get new_tenant_password_url

    assert_response :success
    assert_select "title", text: "Reset password · conectar"
    assert_select "h1", "Reset password"
    assert_select "[data-auth-window=activity][aria-hidden=true]"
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

  test "a tenant account without a password gets the set-password mail and form" do
    Tenancy::Record.with_tenant("acme") { @tenant_user.update_column(:password_digest, nil) }

    perform_enqueued_jobs { post tenant_password_url, params: { email: @tenant_user.email } }
    assert_equal "Set your password", ActionMailer::Base.deliveries.last.subject

    token = Tenancy::Record.with_tenant("acme") { @tenant_user.password_reset_token }
    get edit_tenant_password_url(token, host: "acme.conectar.localhost")
    assert_select "title", text: "Set your password · conectar"

    put update_tenant_password_url(token, host: "acme.conectar.localhost"), params: { password: "new", password_confirmation: "new" }
    Tenancy::Record.with_tenant("acme") { assert @tenant_user.reload.authenticate("new") }
  end

  test "a reset link of another tenant is invalid here and changes no password" do
    provision_organization(platform_users(:two), "other")
    token = Tenancy::Record.with_tenant("other") do
      user = Organizations::User.order(:id).first
      assert_equal @tenant_user.id, user.id
      user.password_reset_token
    end

    get edit_tenant_password_url(token, host: "acme.conectar.localhost")
    assert_redirected_to new_tenant_password_url(host: "acme.conectar.localhost")

    put update_tenant_password_url(token, host: "acme.conectar.localhost"), params: { password: "taken-over", password_confirmation: "taken-over" }
    assert_redirected_to new_tenant_password_url(host: "acme.conectar.localhost")
    Tenancy::Record.with_tenant("acme") do
      assert_not @tenant_user.reload.authenticate("taken-over")
      assert @tenant_user.authenticate("password")
    end
  end

  test "a reset link works once" do
    token = Tenancy::Record.with_tenant("acme") { @tenant_user.password_reset_token }
    put update_tenant_password_url(token, host: "acme.conectar.localhost"), params: { password: "new", password_confirmation: "new" }

    put update_tenant_password_url(token, host: "acme.conectar.localhost"), params: { password: "again", password_confirmation: "again" }

    assert_redirected_to new_tenant_password_url(host: "acme.conectar.localhost")
    Tenancy::Record.with_tenant("acme") { assert @tenant_user.reload.authenticate("new") }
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
