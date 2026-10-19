require "test_helper"

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1400 ]

  # Icon buttons and join fields expose a name only via aria-label.
  Capybara.enable_aria_label = true
  # Page form POSTs (multipart records) exceed Capybara's 2s default on CI.
  Capybara.default_max_wait_time = 5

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
  def sign_in_with_email_code(email, link: "Sign in with a code")
    ActionMailer::Base.deliveries.clear
    press link
    assert_selector "form[action$='/login/code']"
    fill_labeled "Email", with: email
    press "Send code"
    assert_text "6-digit code sent to"
    fill_labeled "Code", with: wait_for_code
    press "Continue"
    assert_no_text "6-digit code sent to"
  end

  def wait_for_code
    Timeout.timeout(Capybara.default_max_wait_time) do
      sleep 0.05 until ActionMailer::Base.deliveries.any?
    end
    ActionMailer::Base.deliveries.last.text_part.body.to_s[/\b\d{6}\b/]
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

  def open_listing_new
    open_dialog "New"
  end

  def open_dialog(name)
    open_listing_dialog { find(:link_or_button, name) }
  end

  def open_listing_row_action(row_text, name)
    open_listing_dialog do
      row = find("tr", text: row_text)
      if row.has_no_selector?(:link_or_button, name, wait: 0)
        row.find(:link_or_button, "Actions").click
      end
      row.find(:link_or_button, name)
    end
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

  private
    def open_listing_dialog
      started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      loop do
        return if page.has_selector?("dialog[open]", wait: 0)
        if Process.clock_gettime(Process::CLOCK_MONOTONIC) - started > Capybara.default_max_wait_time
          assert_selector "dialog[open]"
        end

        begin
          page.execute_script("arguments[0].click()", yield)
        rescue Capybara::ElementNotFound, Selenium::WebDriver::Error::StaleElementReferenceError
        end
        sleep 0.05
      end
    end
end
