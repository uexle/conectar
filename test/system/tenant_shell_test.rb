require "application_system_test_case"

class TenantShellTest < ApplicationSystemTestCase
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    Capybara.app_host = "http://acme.conectar.localhost"
    self.default_url_options = { host: "acme.conectar.localhost" }
    @project = Tenancy::Record.with_tenant("acme") { Organizations::Project.order(:id).first }
    @shop = Tenancy::Record.with_tenant("acme") { Organizations::Project.create!(name: "Shop") }
    @was = Rails.configuration.x.new_interface
    Rails.configuration.x.new_interface = true
  end

  teardown do
    Rails.configuration.x.new_interface = @was
    page.current_window.resize_to(1400, 1400)
    Capybara.app_host = "http://conectar.localhost"
    self.default_url_options = { host: "conectar.localhost" }
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "keyboard only: skip link, switch project, collapse to the rail and open a menu" do
    sign_in_tenant
    visit tenant_project_path(@project)
    assert_selector "aside#app-shell-sidebar[data-collapsed=false]"

    press_key :tab
    assert_equal "Skip to content", focused.text

    find("aside button[aria-haspopup=menu]", text: "Acme").send_keys(:down)
    assert_selector "[role=menu][aria-label=Project] a:focus", text: "Acme"
    press_key :down
    press_key :enter
    assert_current_path tenant_project_path(@shop)
    assert_selector "aside button[aria-haspopup=menu]", text: "Shop"

    find("aside button[aria-label='Collapse sidebar']").send_keys(:enter)
    assert_selector "aside[data-collapsed=true]"
    assert_selector "aside button[aria-expanded=false][aria-label='Expand sidebar']"
    # The rail hides their text; the browser still names the buttons.
    assert_equal [ "Shop", "One User, Owner" ], all("aside button[aria-haspopup=menu]").map { |button| button.native.accessible_name }
    assert_equal "1", page.driver.browser.manage.cookie_named("chrome_collapsed")[:value]
    visit tenant_project_path(@shop)
    assert_selector "aside[data-collapsed=true]"

    find("aside a[data-nav-key=users]").send_keys(:enter)
    assert_current_path tenant_users_path
    assert_selector "aside a[data-nav-key=users][aria-current=page]"
    assert_includes URI.decode_www_form_component(page.driver.browser.manage.cookie_named("recent_nav")[:value]), "users"

    find("aside button[aria-label='Expand sidebar']").send_keys(:enter)
    assert_selector "aside[data-collapsed=false]"
    assert_selector "aside nav", text: "Users"
  end

  test "on a narrow screen the navigation is a drawer that gives the focus back" do
    sign_in_tenant
    page.current_window.resize_to(375, 800)
    visit tenant_project_path(@project)
    assert_no_selector "aside#app-shell-sidebar", visible: :visible
    assert_equal true, page.evaluate_script("document.documentElement.scrollWidth <= window.innerWidth")

    find("header button[aria-label='Open navigation']").send_keys(:enter)
    assert_selector "dialog[open] nav a[data-nav-key=users]"
    press_key :escape
    assert_no_selector "dialog[open]"
    assert_equal "Open navigation", focused["aria-label"]

    find("header button[aria-label='Open navigation']").send_keys(:enter)
    find("dialog[open] nav a[data-nav-key=users]").click
    assert_current_path tenant_users_path
    assert_no_selector "dialog[open]"
  end

  private
    def press_key(*keys)
      page.driver.browser.action.send_keys(*keys).perform
    end

    def focused
      page.driver.browser.switch_to.active_element
    end
end
