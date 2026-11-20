require "test_helper"

class Portal::OrganizationsControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  teardown { destroy_tenant "acme" }

  test "requires authentication" do
    get organization_url

    assert_redirected_to login_url
  end

  test "keeps the route names on the Portal controllers" do
    assert_equal "/dashboard", dashboard_path
    assert_equal "/dashboard/organization", organization_path
    assert_equal "/dashboard/organization/cancel", cancel_organization_path
    assert_equal "/dashboard/plan", plan_path
    assert_equal "portal/organizations", Rails.application.routes.recognize_path("http://conectar.localhost/dashboard/organization")[:controller]
  end

  test "sends to the wizard while there is no ready environment" do
    sign_in_as platform_users(:one)
    get organization_url
    assert_redirected_to dashboard_url

    organization = register
    %w[ requested processing canceling canceled error ].each do |status|
      organization.update_columns(status:)
      get organization_url
      assert_redirected_to dashboard_url, status
    end
  end

  test "shows the environment sheet once it is ready" do
    sign_in_as platform_users(:one)
    register.update_columns(status: "success")
    get organization_url, headers: { "Accept-Language" => "pt-BR" }

    assert_response :success
    assert_select "title", text: "Ambiente · conectar"
    assert_select "main h1", text: "Acme"
    assert_select "#environment-sheet span", text: "Pronto"
    # Narrow says only "Abrir"; the name of the button is the whole "Abrir ambiente" on every width.
    assert_select "form[action=?][method=post][target=_blank] button#environment-open[aria-label=?][data-command=?]", start_portal_handoff_path(slug: "acme"), "Abrir ambiente", "Abrir ambiente" do
      assert_select "span.sm\\:hidden", text: "Abrir"
      assert_select "span.max-sm\\:hidden", text: "Abrir ambiente"
    end
    assert_select "nav.sticky a[href='#environment-details']", text: "Detalhes"
    assert_select "aside[aria-label='Contexto da página'] kbd", text: "⌘ K"
    assert_select "input[readonly][value=?]", "http://acme.conectar.localhost", count: 1
    assert_select "section#environment-details[aria-label=?]", "Detalhes do ambiente" do
      assert_select "button[data-command='Copiar endereço do ambiente'][data-action='clipboard#copy']"
      assert_select "input[readonly][value=?]", "http://acme.conectar.localhost"
      lines = css_select("[data-fact]").map { |line| line.css("> span").map { |part| part.text.squish }.join(" ") }
      assert_equal [ "Plano Teste", "Identificador acme" ], lines.first(2)
      assert_select "[data-fact] a[href=?]", plan_path, text: "Teste" do
        assert_select "svg[aria-hidden]"
      end
      assert_match(/\ACriado em \d{2}\/\d{2}\/\d{4}\z/, lines.last)
    end
    # One sentence, the way in at its end.
    assert_select "p", text: "Pessoas, uso do plano e configurações ficam dentro do ambiente. Abrir configurações." do
      assert_select "a[href=?]", "http://acme.conectar.localhost/settings", text: "Abrir configurações"
    end
    assert_select "aside a[data-nav-key=organization][aria-current=page]"
    assert_select "form[action=?]", organization_path, false
  end

  test "creates a requested organization and enqueues provision" do
    sign_in_as platform_users(:one)

    assert_enqueued_with(job: Platform::ProvisionTenantJob) do
      post organization_url, params: { platform_organization: { name: "Acme", slug: "acme" } }
    end

    assert_redirected_to dashboard_url
    assert platform_users(:one).reload.organization.requested?
    follow_redirect!
    assert_select "#setup[data-screen=requested]"
  end

  test "a user without a password creates the environment when the code login is available" do
    user = Platform::User.create!(first_name: "Ada", last_name: "Lovelace", email: "nopass@example.com")
    sign_in_as user

    assert_enqueued_with(job: Platform::ProvisionTenantJob) do
      post organization_url, params: { platform_organization: { name: "Acme", slug: "acme" } }
    end

    assert_redirected_to dashboard_url
  end

  test "a user without a password cannot create the environment without mail" do
    user = Platform::User.create!(first_name: "Ada", last_name: "Lovelace", email: "nopass@example.com")
    sign_in_as user

    with_mail_unconfigured do
      assert_no_enqueued_jobs only: Platform::ProvisionTenantJob do
        post organization_url, params: { platform_organization: { name: "Acme", slug: "acme" } }
      end
      assert_response :unprocessable_entity
      assert_select "#setup[data-screen=password]"
      assert_select "form[action=?]", organization_path, false
      assert_select "[data-flash=alert]", /Set a password/
    end
    assert_nil user.reload.organization
  end

  test "a user with a password creates the environment without mail" do
    sign_in_as platform_users(:one)

    with_mail_unconfigured do
      assert_enqueued_with(job: Platform::ProvisionTenantJob) do
        post organization_url, params: { platform_organization: { name: "Acme", slug: "acme" } }
      end
    end
  end

  test "cancels a requested organization" do
    sign_in_as platform_users(:one)
    register

    post cancel_organization_url

    assert_redirected_to dashboard_url
    assert platform_users(:one).reload.organization.canceling?
  end

  test "cancel does nothing once creation started" do
    sign_in_as platform_users(:one)
    register.update_columns(status: "processing")

    post cancel_organization_url

    assert_redirected_to dashboard_url
    assert platform_users(:one).reload.organization.processing?
  end

  test "one user cannot cancel or see another user's environment" do
    other = register(platform_users(:two))
    sign_in_as platform_users(:one)

    post cancel_organization_url
    assert other.reload.requested?

    other.update_columns(status: "success")
    get organization_url
    assert_redirected_to dashboard_url
  end

  test "rejects a reserved slug on the environment step, keeping what was typed" do
    sign_in_as platform_users(:one)

    assert_no_enqueued_jobs only: Platform::ProvisionTenantJob do
      post organization_url, params: { platform_organization: { name: "My Admin", slug: "admin" } }
    end

    assert_response :unprocessable_entity
    assert_nil platform_users(:one).reload.organization
    assert_select "#setup[data-screen=environment]"
    assert_select "ol > li[aria-current=step]", text: /Environment/
    assert_select "input[name=?][value=?]", "platform_organization[name]", "My Admin"
    assert_select "input#platform_organization_slug[value=admin][aria-invalid=true][aria-describedby~=platform_organization_slug-error]"
    assert_select "#platform_organization_slug-error", text: /reserved/i, count: 1
    assert_select "[data-flash=alert]", count: 0
  end

  test "a blank name shows on its field only" do
    sign_in_as platform_users(:one)

    post organization_url, params: { platform_organization: { name: "", slug: "acme" } }

    assert_response :unprocessable_entity
    assert_select "input[name=?][aria-invalid=true][aria-describedby~=platform_organization_name-error]", "platform_organization[name]"
    assert_select "#platform_organization_name-error", count: 1
    assert_select "[data-flash=alert]", count: 0
  end

  test "an error with no control on the environment step stays in the toast, once" do
    sign_in_as platform_users(:one)
    original = Platform::Organization.method(:register)
    Platform::Organization.define_singleton_method(:register) do |**|
      Platform::Organization.new.tap { it.errors.add(:base, "Provisioning is closed") }
    end
    begin
      post organization_url, params: { platform_organization: { name: "Acme", slug: "acme" } }
    ensure
      Platform::Organization.define_singleton_method(:register, original)
    end

    assert_response :unprocessable_entity
    assert_select "[data-flash=alert]", text: /Provisioning is closed/, count: 1
  end

  test "rejects a slug already used by another organization" do
    register(platform_users(:two))
    sign_in_as platform_users(:one)

    assert_no_enqueued_jobs only: Platform::ProvisionTenantJob do
      post organization_url, params: { platform_organization: { name: "Acme One", slug: "acme" } }
    end

    assert_response :unprocessable_entity
    assert_nil platform_users(:one).reload.organization
    assert_select "input[name=?][value=?]", "platform_organization[name]", "Acme One"
    assert_select "#platform_organization_slug-error", text: /taken/i, count: 1
    assert_select "[data-flash=alert]", count: 0
  end

  test "rejects a second organization while one is in flight" do
    sign_in_as platform_users(:one)
    register

    assert_no_difference "Platform::Organization.count" do
      post organization_url, params: { platform_organization: { name: "Beta", slug: "beta" } }
    end

    assert_redirected_to dashboard_url
    assert_equal "acme", platform_users(:one).reload.organization.slug
  end

  test "requests again after the retry wait" do
    sign_in_as platform_users(:one)
    organization = register
    organization.update_columns(status: "error", retry_available_at: 1.minute.ago)

    assert_enqueued_with(job: Platform::ProvisionTenantJob) do
      post organization_url, params: { platform_organization: { name: "Acme Again", slug: "acme" } }
    end

    assert_redirected_to dashboard_url
    assert organization.reload.requested?
    assert_equal "Acme Again", organization.name
  end

  test "rejects a reserved slug on retry without dropping the organization" do
    sign_in_as platform_users(:one)
    organization = register
    organization.update_columns(status: "error", retry_available_at: 1.minute.ago)

    post organization_url, params: { platform_organization: { name: "Admin", slug: "admin" } }

    assert_response :unprocessable_entity
    assert_select "#setup[data-screen=environment]"
    assert_select "[data-flash=alert]", count: 0
    organization.reload
    assert organization.errored?
    assert_equal "acme", organization.slug
  end

  test "does not serve the organization on a tenant host" do
    sign_in_as platform_users(:one)
    get "http://acme.conectar.localhost/dashboard/organization"

    assert_response :not_found
  end

  private
  def register(user = platform_users(:one))
    Platform::Organization.register(platform_user: user, name: "Acme", slug: "acme")
  end
end
