require "test_helper"

# A matcher that reads a node while Turbo swaps the page can get it half gone. Chromedriver usually
# says so as a stale element, which Capybara's waiting retries; sometimes it answers
# `unknown error: ... Node with given id does not belong to the document` instead, which ends the
# test at once. It is the same stale node, so it is retried the same way.
module RetryDetachedNode
  DETACHED = "Node with given id does not belong to the document"

  protected

  def catch_error?(error, errors = nil)
    if error.is_a?(Selenium::WebDriver::Error::UnknownError) && error.message.include?(DETACHED)
      error = Selenium::WebDriver::Error::StaleElementReferenceError.new(error.message)
    end
    super
  end
end
Capybara::Node::Base.prepend(RetryDetachedNode)

# Chrome 158 rejects Storage.clearDataForOrigin with origin "*". Capybara 3.40.0
# still sends that on reset (https://github.com/teamcapybara/capybara/issues/2865).
require "capybara/selenium/driver_specializations/chrome_driver"

module ChromeResetWithoutWildcardOrigin
  private

  def execute_cdp(cmd, params = {})
    return super unless cmd == "Storage.clearDataForOrigin" && params[:origin] == "*"

    types = params[:storageTypes].to_s.split(",")
    super("Network.clearBrowserCookies") if types.delete("cookies")

    origin = Capybara.current_session.server&.base_url
    super(cmd, params.merge(origin:, storageTypes: types.join(","))) if origin && types.any?
  end
end
if Gem.loaded_specs["capybara"].version <= Gem::Version.new("3.40.0")
  Capybara::Selenium::Driver::ChromeDriver.prepend(ChromeResetWithoutWildcardOrigin)
end

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  include MailTestHelper

  driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1400 ]

  # Icon buttons and join fields expose a name only via aria-label.
  Capybara.enable_aria_label = true
  # Page form POSTs (multipart records) exceed Capybara's 2s default on CI.
  Capybara.default_max_wait_time = 5

  # Forgery protection (token and origin check) is on as in production, so a POST production would
  # refuse breaks the journey. The flag is process-wide and the other tests in the worker run with it
  # off (config/environments/test.rb), so the teardown puts back the value it found.
  setup do
    @forgery_protection_was = ActionController::Base.allow_forgery_protection
    ActionController::Base.allow_forgery_protection = true
  end

  teardown { ActionController::Base.allow_forgery_protection = @forgery_protection_was }

  setup do
    Capybara.always_include_port = true
    Capybara.app_host = "http://conectar.localhost"
    self.default_url_options = { host: "conectar.localhost" }
  end

  def sign_in_tenant(email = platform_users(:one).email)
    visit tenant_login_path
    email_field = find_field("Email")
    password_field = find_field("Password")
    # Direct property set — fill_in occasionally leaves email empty under
    # headless Chrome (HTML5 required then blocks submit on CI).
    page.execute_script(
      "arguments[0].value = arguments[2]; arguments[1].value = arguments[3];" \
      "arguments[0].dispatchEvent(new Event('input', { bubbles: true }));" \
      "arguments[1].dispatchEvent(new Event('input', { bubbles: true }));",
      email_field, password_field, email, "password"
    )
    assert_equal email, email_field.value
    page.execute_script("arguments[0].click()", find(:link_or_button, "Log in"))
    assert_no_field "Email"
    assert_no_current_path tenant_login_path
  end

  # Page.click on the control through JS (the shell overlay swallows native clicks on CI).
  def press(name)
    page.execute_script("arguments[0].click()", find(:link_or_button, name))
  end

  # Enters through the email code, reading it from the delivered mail. Needs the inline queue
  # (Authentication::EmailCodeJob runs in the server thread), as the callers set up.
  def sign_in_with_email_code(email, link: "Get a code by email")
    ActionMailer::Base.deliveries.clear
    press link
    assert_selector "form[action$='/login/code']"
    fill_labeled "Email", with: email
    press "Send code"
    assert_text "Check your email"
    type_code wait_for_code
    assert_no_text "Check your email"
  end

  # Types the code digit by digit into the Ui::CodeInput boxes and never presses the button: the
  # sixth digit submits the form. Each box gets its digit through an input event, as the keyboard
  # would, without native keys (see `press`).
  def type_code(code)
    boxes = all("[data-ui--code-input-target=digit]", count: code.length)
    boxes.zip(code.chars).each do |box, digit|
      page.execute_script(
        "arguments[0].focus(); arguments[0].value = arguments[1];" \
        "arguments[0].dispatchEvent(new InputEvent('input', { bubbles: true, data: arguments[1], inputType: 'insertText' }));",
        box, digit
      )
    end
  end

  def wait_for_code
    repeat_until(timeout: Capybara.default_max_wait_time, pause: 0.05, message: "no code was delivered") { ActionMailer::Base.deliveries.any? }
    delivered_code
  end

  # A keydown dispatched from the focused element (or `on:`), for what the page's shortcuts listen to.
  # After a Turbo visit the headless Chrome window can lose its focus (blur on history.pushState);
  # the next native key gives it back but never reaches the page. Use this right after a visit.
  def shortcut(key, on: nil, **modifiers)
    page.execute_script(
      "(arguments[2] || document.activeElement || document.body).dispatchEvent(new KeyboardEvent('keydown', { key: arguments[0], bubbles: true, cancelable: true, ...arguments[1] }))",
      key, modifiers, on
    )
  end

  # Replaces the value of a field and tells the page, as typing would, without native keys.
  def type_js(field, text)
    page.execute_script(
      "arguments[0].focus(); arguments[0].value = arguments[1]; arguments[0].dispatchEvent(new InputEvent('input', { bubbles: true, data: arguments[1], inputType: 'insertText' }));",
      field, text
    )
  end

  # For what only a native key can show (Tab moving the focus, a touch gesture, typing into a grid
  # cell): waits until the window has its focus, so the key does not go to giving it back.
  def await_window_focus
    page.execute_script("window.focus()")
    assert_eventually("the window did not get its focus back") { page.evaluate_script("document.hasFocus()") }
  end

  # Native keys to the page, once the window has its focus.
  def native_keys(*keys)
    await_window_focus
    page.driver.browser.action.send_keys(*keys).perform
  end

  def native_ctrl(key)
    await_window_focus
    page.driver.browser.action.key_down(:control).send_keys(key).key_up(:control).perform
  end

  # Clicks what the selector finds through JS: native clicks get lost now and then in headless Chrome.
  def click_js(selector, **options)
    page.execute_script("arguments[0].click()", find(selector, **options))
  end

  # For a step that loads the record panel from a row (data-turbo-action=advance). Once the frame
  # shows the record, Turbo still starts a visit of its own for the address, and that visit cancels
  # any visit started before it: Open, Close panel or a crumb clicked as soon as the title appears
  # is lost. Waits for Turbo's visit to end: the first turbo:load after the frame's turbo:frame-load,
  # so a page visit still ending when the block starts (activate "Note") does not count.
  def loading_panel
    page.execute_script(<<~JS)
      window.panelVisit = "pending"
      document.addEventListener("turbo:frame-load", () => {
        document.addEventListener("turbo:load", () => window.panelVisit = "done", { once: true })
      }, { once: true })
    JS
    yield
    assert_eventually("the panel's visit did not end") { page.evaluate_script("window.panelVisit") == "done" }
  end

  def activate(name)
    page.execute_script("arguments[0].click()", find("main").find(:link_or_button, name))
  end

  # Sidebar, navbar, toast. exact: true so Close does not match Close sidebar
  # (the full-screen overlay).
  def activate_nav(name)
    page.execute_script("arguments[0].click()", find(:link_or_button, name, exact: true))
  end

  # Wrapped daisyUI toggle: native click on the checkbox inverts twice; a
  # coordinate click after resize_to often hits the chrome overlay instead.
  def toggle_labeled(name)
    field = find_field(name)
    wanted = !field.checked?
    page.execute_script("arguments[0].click()", field.find(:xpath, "./ancestor::label[1]"))
    assert_field name, checked: wanted
  end

  # Direct property set — fill_in occasionally leaves required fields empty under
  # headless Chrome (HTML5 validation then blocks submit on CI).
  def fill_labeled(name, with:)
    field = find_field(name)
    page.execute_script(
      "arguments[0].focus(); arguments[0].value = arguments[1];" \
      "arguments[0].dispatchEvent(new Event('input', { bubbles: true }));" \
      "arguments[0].dispatchEvent(new Event('change', { bubbles: true }));",
      field, with
    )
    assert_field name, with: with
  end

  # requestSubmit without waiting for the control to leave (settings Save stays).
  def submit_form(name)
    control = find("main").find(:link_or_button, name)
    page.execute_script(
      "arguments[0].form ? arguments[0].form.requestSubmit(arguments[0]) : arguments[0].click()",
      control
    )
  end

  # Full-page submit in main (Create/Save). requestSubmit, then wait until the
  # control leaves — activate + assert_text is not a wait: input values are not
  # visible text, and a slow POST still shows the form.
  def submit_main(name)
    submit_form(name)
    within("main") { assert_no_selector :link_or_button, name }
  end

  def submit_open_dialog(name)
    dialog = find("dialog[open]")
    control = dialog.find(:link_or_button, name)
    page.execute_script(
      "arguments[0].form ? arguments[0].form.requestSubmit(arguments[0]) : arguments[0].click()",
      control
    )
    assert_no_selector "dialog[open]"
  end

  # For what only the browser knows and no matcher reads (a script's answer, a style, the focus):
  # a bare `assert page.evaluate_script(...)` reads once, right after the action.
  def assert_eventually(message)
    page.document.synchronize { raise Capybara::ExpectationNotMet, message unless yield }
  end

  # The box of the first element matching `selector`, in viewport pixels ("left", "right", "top", "bottom", "width").
  def box_of(selector)
    page.evaluate_script(<<~JS, selector)
      (({ left, right, top, bottom, width }) => ({ left, right, top, bottom, width }))(document.querySelector(arguments[0]).getBoundingClientRect())
    JS
  end
end
