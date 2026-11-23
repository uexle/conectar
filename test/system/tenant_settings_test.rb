require "application_system_test_case"

class TenantSettingsTest < ApplicationSystemTestCase
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    Capybara.app_host = "http://acme.conectar.localhost"
    self.default_url_options = { host: "acme.conectar.localhost" }
  end

  teardown do
    page.current_window.resize_to(1400, 1400)
    Capybara.app_host = "http://conectar.localhost"
    self.default_url_options = { host: "conectar.localhost" }
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  # The appearance applies in the browser (data-theme), with no reload: the lockup follows it by CSS.
  test "Account saves and discards within a section even with single keys off" do
    sign_in_tenant
    Tenancy::Record.with_tenant("acme") { Organizations::User.find_by!(email: platform_users(:one).email).update!(keyboard_shortcuts: false) }
    visit tenant_account_path
    assert_selector "aside kbd", text: "⌘ S"
    assert_selector "aside", text: "Discard changes"

    field = find_field("First name")
    assert unhandled_key(field, "Escape"), "a pristine section leaves Esc alone"
    assert unhandled_key(find("h1"), "s", ctrl: true), "a key outside the forms is not intercepted"
    preference = find("#account-preferences input[type=radio]", visible: :all, match: :first)
    assert unhandled_key(preference, "s", ctrl: true), "the auto-submit preferences do not intercept Save"

    fill_labeled "First name", with: "Discarded"
    native_keys :escape
    assert_field "First name", with: "One"

    fill_labeled "First name", with: "Keyboard"
    native_ctrl "s"
    assert_selector "h1", text: "Keyboard User"
    visit tenant_account_path
    assert_field "First name", with: "Keyboard"
  end

  test "the sidebar lockup follows a live appearance change, over either system scheme" do
    sign_in_tenant
    visit tenant_account_path
    lockup = ->(src) { assert_selector "aside img[alt=conectar][src='#{src}']", count: 1 }

    lockup.call "/brand/full-logo-light.svg"
    choose_appearance "Dark"
    lockup.call "/brand/full-logo-dark.svg"
    choose_appearance "Light"
    lockup.call "/brand/full-logo-light.svg"

    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [ { name: "prefers-color-scheme", value: "dark" } ])
    choose_appearance "System"
    lockup.call "/brand/full-logo-dark.svg"
    choose_appearance "Light"
    lockup.call "/brand/full-logo-light.svg"
  ensure
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [])
  end

  test "language and shortcuts preserve the Account scroll and keep palette destinations searchable" do
    sign_in_tenant
    page.current_window.resize_to(1440, 620)
    visit tenant_account_path

    before = change_account_preference("locale", "pt-BR")
    assert_selector "html[lang='pt-BR']"
    assert_text "Conta atualizada"
    assert_in_delta before, account_scroll, 1
    assert_selector "nav a[href='#account-preferences'][aria-current=location]"
    open_projects_from_palette

    visit tenant_account_path
    before = change_account_preference("keyboard_shortcuts", "false")
    assert_selector "[data-controller~=keyboard]:not([data-action*='keyboard#press'])"
    assert_no_selector "[data-go-key]", visible: :all
    assert_in_delta before, account_scroll, 1
    open_projects_from_palette
  end

  test "the side navigation scrolls inside the page and follows it, on one scroll" do
    sign_in_tenant
    page.current_window.resize_to(1600, 600)
    visit tenant_account_path
    assert_selector "h1"
    scroller = "document.querySelector('[data-controller=settings-nav]')"
    assert_selector "nav a[aria-current=location]", text: "Profile"
    assert_eventually("the document itself scrolls") { evaluate_script("document.documentElement.clientHeight == document.documentElement.scrollHeight") }
    assert_eventually("the columns do not sit at even gaps") { evaluate_script(<<~JS).uniq.size == 1 }
      (() => {
        const page = #{scroller}.getBoundingClientRect()
        const [ nav, content, rail ] = [ ...#{scroller}.firstElementChild.children ].map((column) => column.getBoundingClientRect())
        return [ nav.left - page.left, content.left - nav.right, rail.left - content.right, page.left + #{scroller}.clientWidth - rail.right ].map(Math.round)
      })()
    JS

    url = current_url
    activate_nav "Security"
    assert_selector "nav a[aria-current=location]", text: "Security"
    assert_no_selector "nav a[aria-current=location]", text: "Profile"
    assert page.document.synchronize { evaluate_script("#{scroller}.scrollTop").positive? || raise(Capybara::ElementNotFound) }
    assert_equal "#{url}#account-security", current_url

    # The click holds its link for a moment and a scroll inside the hold marks nothing, so it repeats until one counts.
    assert_eventually("the scroll never marked Sessions") do
      execute_script("#{scroller}.scrollTop = #{scroller}.scrollHeight; #{scroller}.dispatchEvent(new Event('scroll'))")
      has_selector?("nav a[aria-current=location]", text: "Sessions", wait: 0)
    end
    assert_selector "aside", text: /shortcuts/i

    page.current_window.resize_to(390, 844)
    assert_no_selector ".xl\\:block nav[aria-label='Account sections']"
    assert_selector "div.xl\\:hidden nav[aria-label='Account sections'] a[aria-current=page]", text: "Profile"
  end

  test "on a narrow screen one button sits under the code boxes and turns into Verify" do
    sign_in_tenant
    page.current_window.resize_to(390, 844)
    visit tenant_account_path(section: "account-security")
    assert_selector "h1"

    boxes = find("#account-email-code [role=group]").rect
    assert_no_button "Verify"
    assert_operator find_button("Send code").rect.y, :>, boxes.y + boxes.height - 1

    submit_form "Send code"
    assert_button "Verify"
    assert_no_button "Send code"
    assert_operator find_button("Verify").rect.y, :>, find("#account-email-code [role=group]").rect.y
  end

  test "owner toggles a scheme and member does not see settings" do
    sign_in_tenant
    page.current_window.resize_to(1280, 800)
    activate_nav "Settings"
    assert_selector "h1", text: "Environment settings"
    assert_field "Token (JWT)", checked: true
    assert_field "Basic", checked: true

    page.current_window.resize_to(390, 844)
    assert_selector :link_or_button, "Open navigation"
    press "API"
    toggle_labeled "Basic"
    page.execute_script("arguments[0].focus()", find_field("Basic"))
    native_ctrl "s"
    assert_text "Settings updated"
    assert_field "Basic", checked: false
    activate_nav "Dismiss"
    activate_nav "Open navigation"
    assert_link "Settings"
    visit tenant_account_path
    assert_text "Account"

    page.current_window.resize_to(1280, 800)
    activate_nav "Settings"
    toggle_labeled "Basic"
    toggle_labeled "Token (JWT)"
    submit_form "Save API"
    assert_text "Settings updated"
    assert_field "Token (JWT)", checked: false
    assert_field "Basic", checked: true
    visit tenant_settings_path
    assert_field "Token (JWT)", checked: false

    toggle_labeled "Token (JWT)"
    submit_form "Save API"
    assert_text "Settings updated"
    assert_field "Token (JWT)", checked: true

    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(
        first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password"
      )
    end
    click_js "aside button[aria-haspopup=menu]", text: "One User"
    activate_nav "Log out"
    sign_in_tenant "member@example.com"

    assert_current_path tenant_root_path
    assert_text "You do not have access to any area yet"
    assert_no_link "Settings"
    visit tenant_settings_path
    assert_selector "h1", text: "You don't have access to this page"
  end

  private
    def change_account_preference(name, value)
      field = find("#account-preferences input[name$='[#{name}]'][value='#{value}']", visible: :all)
      execute_script(<<~JS, field)
        const scroller = document.querySelector("[data-controller~=settings-nav]")
        const control = arguments[0].closest("label")
        scroller.scrollTop += control.getBoundingClientRect().top - scroller.getBoundingClientRect().top - scroller.clientHeight / 2
      JS
      before = account_scroll
      assert_operator before, :>, 0
      execute_script("arguments[0].click()", field)
      before
    end

    def account_scroll
      evaluate_script("document.querySelector('[data-controller~=settings-nav]').scrollTop")
    end

    def open_projects_from_palette
      shortcut("k", ctrlKey: true)
      within "dialog[open][data-command-palette-target=dialog]" do
        type_js(find("[role=combobox]"), "projetos")
        assert_selector "[role=option][aria-selected=true]", text: "Projetos"
        shortcut("Enter", on: find("[role=combobox]"))
      end
      assert_current_path tenant_projects_path
    end

    def unhandled_key(element, key, ctrl: false)
      page.evaluate_script(<<~JS, element, key, ctrl)
        arguments[0].dispatchEvent(new KeyboardEvent("keydown", { key: arguments[1], ctrlKey: arguments[2], bubbles: true, cancelable: true }))
      JS
    end

    def choose_appearance(label)
      page.execute_script("arguments[0].click()", find("label", text: label, exact_text: true))
      assert_eventually("the theme follows #{label}") { evaluate_script("document.documentElement.dataset.theme || 'system'") == { "Dark" => "conectar-dark", "Light" => "conectar", "System" => "system" }.fetch(label) }
    end
end
