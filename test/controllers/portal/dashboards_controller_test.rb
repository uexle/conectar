require "test_helper"

class Portal::DashboardsControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  teardown { destroy_tenant "acme" }

  test "requires authentication" do
    get dashboard_url

    assert_redirected_to login_url
  end

  test "shows the home screen in the new shell when signed in" do
    sign_in_as platform_users(:one)
    get dashboard_url

    assert_response :success
    assert_select "title", text: "Home · conectar"
    assert_select "html[data-ui]"
    assert_select "#chrome", false
    assert_select "main", count: 1
    assert_select "main#main h1", text: "Hi, One"
    assert_select "aside#app-shell-sidebar [data-host=portal]", text: "Portal"
    assert_select "aside#app-shell-sidebar [data-host=portal] svg", false
    assert_equal %w[ home organization plan ], css_select("aside#app-shell-sidebar nav a[data-nav-key]").map { |link| link["data-nav-key"] }
    assert_equal [ "Home", "Environment", "Plan" ], css_select("aside#app-shell-sidebar nav a[data-nav-key]").map { |link| link["aria-label"] }
    assert_select "aside#app-shell-sidebar nav p", false
    assert_select "aside nav a[data-nav-key=organization][href=?]", organization_path
    assert_select "aside [role=menu][aria-label=Account] a[href=?]", account_path, text: "Account"
    assert_select "aside [role=menu][aria-label=Account] form[action=?]", logout_path
    assert_select "aside button[aria-haspopup=menu]", text: /Test/
    assert_select "header > div.shrink-0", false
    assert_select "dialog[aria-label='Command palette'] a[role=option][href=?]", account_path, text: "Account"
    assert_select "dialog[aria-label='Command palette'] [data-records-url]", false
    assert_select "a[href*=admin]", false
  end

  test "the portal names its screens in Portuguese" do
    sign_in_as platform_users(:one)
    get dashboard_url, headers: { "Accept-Language" => "pt-BR" }

    assert_equal [ "Início", "Ambiente", "Plano" ], css_select("aside#app-shell-sidebar nav a[data-nav-key]").map { |link| link["aria-label"] }
    assert_select "aside#app-shell-sidebar [data-host=portal]", text: "Portal"
  end

  test "keeps the legacy chrome with the flag" do
    sign_in_as platform_users(:one)
    with_new_interface(false) { get dashboard_url }

    assert_response :success
    assert_select "#chrome"
    assert_select "#app-shell-sidebar", false
    assert_select "main#setup[data-screen=plan]"
    assert_select "input[name*=slug]", false
    assert_select "a", text: "Product", count: 0
  end

  test "staff signed in on the portal still has no admin link" do
    sign_in_as platform_users(:staff)
    get dashboard_url

    assert_response :success
    assert_select "a[href*=admin]", false
  end

  test "the legacy chrome renders a floating sidebar with search, screens and profile" do
    sign_in_as platform_users(:one)
    with_new_interface(false) { get dashboard_url }

    assert_select "[data-controller=sidebar]"
    assert_select "aside button[aria-label=?] #chrome-sidebar-mark", "Open sidebar"
    assert_select "aside a#chrome-sidebar-lockup[href=?]", dashboard_path
    assert_select "aside a #chrome-sidebar-mark", false
    assert_select ".max-w-\\[90rem\\].mx-auto"
    assert_select "aside picture source[srcset=?][media=?]", "/brand/logo-dark.svg", "(prefers-color-scheme: dark)"
    assert_select "aside picture img[src=?]", "/brand/logo-dark-monotone.svg"
    assert_select "input#sidebar-search[class*='placeholder:text-neutral-content']"
    assert_select "kbd", text: "⌘"
    assert_select "kbd", text: "K"
    assert_select "kbd", text: "Ctrl", count: 0
    assert_select "[role=separator]", count: 3
    assert_select "aside [data-section-part], aside [data-section-rail], aside [data-section], #chrome-flyout-models", false
    assert_select "aside li[data-key=organization] a[data-rail-label][aria-label]"
    assert_select ".divider", false
    assert_select "aside a[href=?][aria-current=page]", dashboard_path, text: /Home/
    assert_select "aside a[href=?]", organization_path, text: /Organization/
    assert_select "aside a[href=?]", plan_path, text: /Plans/
    assert_select "aside a[href=?]", account_path, text: /Account/
    assert_select "aside a[href=?] svg", dashboard_path
    assert_select "form[action=?] button[aria-label=?]", logout_path, "Log out"
    assert_select "aside p", text: "One User"
    assert_select "aside p", text: "Test"
    assert_select "button[aria-label=?]", "Collapse sidebar"
    assert_select ".navbar"
    assert_select ".navbar .navbar-center img[alt=?]", "conectar"
    assert_select ".navbar button[aria-label=?]", "Open sidebar"
    assert_select "aside button[aria-label=?]", "Open sidebar"
    assert_select "button[aria-label=?]", "Close sidebar"
    assert_select "aside button", text: /Collapse sidebar/, count: 0
    assert_select ".breadcrumbs", text: /Home/
    assert_select ".breadcrumbs svg", count: 1
    assert_select ".breadcrumbs svg path[d^=?]", "M224,120"
    assert_select ".max-w-\\[90rem\\]"
    assert_select ".max-w-\\[90rem\\] .breadcrumbs", false
    assert_select "main#setup"
    assert_select "button.btn-outline", text: "Download", count: 0
    assert_select "a[href*=admin]", false
  end

  test "renders a collapsed shell when the collapsed cookie is set" do
    sign_in_as platform_users(:one)
    cookies[:chrome_collapsed] = "1"
    get dashboard_url
    assert_select "aside#app-shell-sidebar[data-collapsed=true]"

    with_new_interface(false) { get dashboard_url }
    assert_select "#chrome[data-collapsed=true][data-shell=rail]"
    assert_select "#chrome[data-sidebar-collapsed-value=true]"
  end

  test "without an environment the wizard starts on the plan step" do
    sign_in_as platform_users(:one)
    get dashboard_url, headers: { "Accept-Language" => "pt-BR" }

    assert_select "#setup[data-screen=plan]"
    assert_select "main h1", text: "Olá, One"
    assert_select "main h1 + p", text: "Para começar, escolha um plano."
    assert_equal [ "1 Plano", "2 Ambiente", "3 Criação", "4 Pronto" ], css_select("ol[aria-label='Criação do ambiente'] > li").map { |li| li.text.squish }
    assert_select "ol > li[aria-current=step]", text: "1 Plano"
    assert_select "#setup-plan form[action=?][method=get] input[type=hidden][name=step][value=environment]", dashboard_path
    assert_select "#setup-plan input[type=radio][name=plan][value=test][checked]"
    assert_select "#setup-plan input[type=radio][name=plan][value=standard][disabled]"
    assert_select "#setup-plan label", text: /Padrão.*Sem limite de projetos, tabelas e pessoas.*Em breve/m
    assert_select "#setup-plan label", text: /Para conhecer o conectar e começar a montar/
    assert_select "#setup-plan a[href=?]", plan_path, text: "Comparar planos"
    assert_select "#setup-plan button[type=submit]", text: "Continuar"
    assert_select "turbo-cable-stream-source", false
    assert_select "#setup-plan .card, #setup-plan .btn", false
  end

  test "a refresh morphs the page so the progress bar can glide" do
    sign_in_as platform_users(:one)
    get dashboard_url

    assert_select "meta[name=turbo-refresh-method][content=morph]"
    assert_select "meta[name=turbo-refresh-scroll][content=preserve]"
  end

  test "continue moves to the environment step without writing anything" do
    sign_in_as platform_users(:one)

    assert_no_difference "Platform::Organization.count" do
      get dashboard_url(step: "environment", plan: "standard")
    end

    assert_select "#setup[data-screen=environment]"
    assert_select "ol > li[aria-current=step]", text: /Environment/
    assert_select "ol > li:first-child .sr-only", text: "(done)"
    assert_select "#setup-environment form[action=?][method=post][data-controller=organization-url]", organization_path
    assert_select "input[name=?][required]", "platform_organization[name]"
    assert_select "input[name=?][data-organization-url-target=slug]", "platform_organization[slug]"
    assert_select "code[data-organization-url-target=preview]", text: "http://acme.conectar.localhost"
    assert_select "a[href=?]", dashboard_path, text: "Back"
    assert_select "button[type=submit]", text: "Create environment"
  end

  test "an unknown step is ignored" do
    sign_in_as platform_users(:one)
    get dashboard_url(step: "creation")

    assert_select "#setup[data-screen=plan]"
  end

  test "the step is ignored while an environment is on its way" do
    sign_in_as platform_users(:one)
    register
    get dashboard_url(step: "environment")

    assert_select "#setup[data-screen=requested]"
    assert_select "input[name*=slug]", false
  end

  test "without a password and without mail the environment step asks for one" do
    user = Platform::User.create!(first_name: "Ada", last_name: "Lovelace", email: "nopass@example.com")
    sign_in_as user

    with_mail_unconfigured { get dashboard_url(step: "environment") }

    assert_select "#setup[data-screen=password]"
    assert_select "ol > li[aria-current=step]", text: /Environment/
    assert_select "form[action=?]", organization_path, false
    assert_select "[role=note]", text: /Set a password first/
    assert_select "a[href=?]", account_path, text: "Set password"
  end

  test "requested shows the queue with the cancel button and subscribes to the stream" do
    sign_in_as platform_users(:one)
    organization = register
    get dashboard_url

    assert_select "#setup[data-screen=requested]"
    assert_select "ol > li[aria-current=step]", text: /Creation/
    assert_select "#provisioning-status[data-state=requested] h2", text: "Request for Acme"
    assert_select "progress[value=10][aria-label=?]", "Request received"
    assert_select "#provisioning-status li[data-phase=received][aria-current=step]"
    assert_select "#provisioning-status form[action=?] button", cancel_organization_path, text: "Cancel request"
    signed = Turbo::StreamsChannel.signed_stream_name([ organization, :provisioning ])
    assert_select "turbo-cable-stream-source[channel=OrganizationProvisioningChannel][signed-stream-name=?]", signed, count: 1
  end

  test "processing shows the phases, the percent and no cancel" do
    sign_in_as platform_users(:one)
    register.update_columns(status: "processing", provisioning_phase: "structure")
    get dashboard_url, headers: { "Accept-Language" => "pt-BR" }

    assert_select "main h1 + p", text: "Seu ambiente está sendo criado."
    assert_select "#provisioning-status h2", text: "Criando Acme"
    assert_select "#provisioning-status p", text: /Pode fechar esta página/
    assert_select "progress[value=55][aria-label=?]", "Estrutura inicial"
    assert_equal %w[ done done current upcoming upcoming ], css_select("#provisioning-status li[data-phase]").map { |li| li["data-phase-state"] }
    assert_select "#provisioning-status p", text: "A criação começou: não é mais possível cancelar."
    assert_select "form[action=?]", cancel_organization_path, false
  end

  test "canceling says creation will not start" do
    sign_in_as platform_users(:one)
    register.cancel
    get dashboard_url

    assert_select "#provisioning-status[data-state=canceling]", text: /Creation will not start/
    assert_select "form[action=?]", cancel_organization_path, false
  end

  test "canceled while waiting shows the disabled button with the minutes left" do
    sign_in_as platform_users(:one)
    freeze_time do
      register.update_columns(status: "canceled", retry_available_at: 41.minutes.from_now + 10.seconds)
      get dashboard_url

      assert_select "#provisioning-status[data-state=canceled] h2", text: "Request canceled"
      assert_select "button[disabled][aria-describedby=provisioning-wait]", text: "Request again"
      assert_select "#provisioning-wait[data-controller=organization-status][data-organization-status-template-value=?]", "Available in %{minutes} min"
      assert_select "[data-organization-status-target=remaining]", text: "Available in 42 min"
      assert_select "#provisioning-retry", false
    end
  end

  test "an error while waiting says nothing was left half done" do
    sign_in_as platform_users(:one)
    register.update_columns(status: "error", retry_available_at: Platform::Organization::RETRY_AFTER.from_now)
    get dashboard_url

    assert_select "#setup[data-screen=error]"
    assert_select "#provisioning-status h2", text: "Could not create Acme"
    assert_select "#provisioning-status p", text: /Nothing was left half done/
    assert_select "button[disabled]", text: "Try again"
    assert_select "input[name*=slug]", false
  end

  test "once the wait is over the retry leads to the environment step with the previous values" do
    sign_in_as platform_users(:one)
    register.update_columns(status: "error", retry_available_at: 1.minute.ago)
    get dashboard_url

    assert_select "#setup[data-screen=error]"
    assert_select "a#provisioning-retry[href=?]", dashboard_path(step: "environment"), text: "Try again"

    get dashboard_url(step: "environment")
    assert_select "#setup[data-screen=environment]"
    assert_select "input[name=?][value=?]", "platform_organization[name]", "Acme"
    assert_select "input[name=?][value=?]", "platform_organization[slug]", "acme"
  end

  test "a canceled request once released asks again" do
    sign_in_as platform_users(:one)
    register.update_columns(status: "canceled", retry_available_at: nil)
    get dashboard_url

    assert_select "#provisioning-status[data-state=canceled] a#provisioning-retry[href=?]", dashboard_path(step: "environment"), text: "Request again"
  end

  test "the first look at a ready environment after watching it shows every step done, then the plain card" do
    sign_in_as platform_users(:one)
    organization = register
    get dashboard_url
    organization.update_columns(status: "success", provisioning_phase: "ready", ready_at: Time.current)

    get dashboard_url
    assert_select "#setup[data-screen=ready]"
    assert_select "main h1 + p", text: "All set. Open the environment to begin."
    assert_select "ol > li .sr-only", text: "(done)", count: 4
    assert_select "ol > li[aria-current]", false
    assert_select "#environment-card[data-variant=welcome] h2", text: "Acme"
    assert_select "#environment-card input[readonly][value=?]", "http://acme.conectar.localhost"
    assert_select "a#provisioning-open[href=?][target=_blank]", "http://acme.conectar.localhost", text: "Open environment"
    assert_select "#environment-card p", text: /code sent to your email/
    assert_select "#environment-card li", count: 2
    assert_select "#environment-card", text: /wave|onda/i, count: 0

    get dashboard_url
    assert_select "#setup[data-screen=return]"
    assert_select "main h1 + p", text: "Acme is ready."
    assert_select "ol[aria-label]", false
    assert_select "#environment-card[data-variant=welcome]"
  end

  test "a ready environment seen for the first time in this session is the welcome card without the steps" do
    sign_in_as platform_users(:one)
    register.update_columns(status: "success", ready_at: Time.current)
    get dashboard_url

    assert_select "#setup[data-screen=return]"
    assert_select "ol[aria-label]", false
    assert_select "#environment-card[data-variant=welcome]"
  end

  test "after a few welcomes the ready environment shrinks to a shortcut" do
    sign_in_as platform_users(:one)
    organization = register
    organization.update_columns(status: "success", ready_at: Time.current)

    Platform::Organization::WELCOME_VIEWS.times do
      get dashboard_url
      assert_select "#environment-card[data-variant=welcome]"
    end
    assert_equal Platform::Organization::WELCOME_VIEWS, organization.reload.welcome_views

    get dashboard_url
    assert_select "#setup[data-screen=shortcut]"
    assert_select "main h1 + p", text: "Your shortcuts to pick up where you left off."
    assert_select "#environment-card[data-variant=compact] h2", text: "Acme"
    assert_select "#environment-card a#environment-open[href=?][target=_blank]", "http://acme.conectar.localhost"
    assert_select "#environment-card a[href=?]", organization_path
    assert_select "#environment-card a[href=?]", plan_path, text: "Test plan"
    assert_select "#environment-card input", false
    assert_select "#environment-card li", false
    assert_equal Platform::Organization::WELCOME_VIEWS, organization.reload.welcome_views
  end

  test "a link prefetched on hover shows the welcome without counting it" do
    sign_in_as platform_users(:one)
    organization = register
    organization.update_columns(status: "success", ready_at: Time.current)

    get dashboard_url, headers: { "X-Sec-Purpose" => "prefetch" }
    assert_select "#environment-card[data-variant=welcome]"
    assert_equal 0, organization.reload.welcome_views

    get dashboard_url
    assert_equal 1, organization.reload.welcome_views
  end

  test "after a week the ready environment is a shortcut even with few visits" do
    sign_in_as platform_users(:one)
    register.update_columns(status: "success", ready_at: (Platform::Organization::WELCOME_DAYS + 1).days.ago)
    get dashboard_url

    assert_select "#setup[data-screen=shortcut]"
    assert_select "#environment-card[data-variant=compact]"
  end

  test "shows an https environment url on an ssl request" do
    https!
    sign_in_as platform_users(:one)
    register.update_columns(status: "success", ready_at: Time.current)
    get dashboard_url

    assert_select "a#provisioning-open[href=?]", "https://acme.conectar.localhost"
  end

  test "shows only the signed-in user's own environment" do
    register(platform_users(:two))
    sign_in_as platform_users(:one)
    get dashboard_url

    assert_select "#setup[data-screen=plan]"
    assert_select "#provisioning-status", false
    assert_select "turbo-cable-stream-source", false
  end

  test "does not serve the dashboard on a tenant host" do
    sign_in_as platform_users(:one)
    get "http://acme.conectar.localhost/dashboard"

    assert_response :not_found
  end

  private
  def register(user = platform_users(:one))
    Platform::Organization.register(platform_user: user, name: "Acme", slug: "acme")
  end
end
