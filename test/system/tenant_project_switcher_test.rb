require "application_system_test_case"

class TenantProjectSwitcherTest < ApplicationSystemTestCase
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    Capybara.app_host = "http://acme.conectar.localhost"
    self.default_url_options = { host: "acme.conectar.localhost" }
  end

  teardown do
    Capybara.app_host = "http://conectar.localhost"
    self.default_url_options = { host: "conectar.localhost" }
    destroy_tenant "acme"
    Platform::Organization.find_by(slug: "acme")&.destroy
  end

  test "collapsed project control expands the sidebar then anchors the menu to it" do
    visit tenant_login_path
    fill_in "Email", with: platform_users(:one).email
    fill_in "Password", with: "password"
    click_on "Log in"

    assert_selector "#chrome[data-mode=desktop]"
    click_button "Collapse sidebar"
    assert_selector "#chrome[data-collapsed=true]"
    assert_selector "#chrome-project-open", visible: true

    # Prefer the collapsed opener — both controls share aria-label "Project".
    find("#chrome-project-open", visible: true).click

    assert_selector "#chrome[data-collapsed=false]"
    assert_selector "#chrome-project-menu", visible: true

    menu_w, trigger_w, menu_l, trigger_l, menu_t, trigger_b, viewport = page.evaluate_script(<<~'JS')
      (function() {
        var menu = document.getElementById("chrome-project-menu")
        var trigger = document.getElementById("chrome-project-trigger")
        var m = menu.getBoundingClientRect()
        var t = trigger.getBoundingClientRect()
        return [m.width, t.width, m.left, t.left, m.top, t.bottom, window.innerWidth]
      })()
    JS

    assert_in_delta trigger_w, menu_w, 16
    assert_in_delta trigger_l, menu_l, 16
    assert_operator menu_t, :>=, trigger_b - 2
    assert_operator menu_w, :<, viewport / 2
  end
end
