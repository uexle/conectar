require "test_helper"

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1400 ]

  # Icon buttons and join fields expose a name only via aria-label.
  Capybara.enable_aria_label = true

  setup do
    Capybara.always_include_port = true
    Capybara.app_host = "http://conectar.localhost"
    self.default_url_options = { host: "conectar.localhost" }
  end

  def open_listing_new
    open_listing_dialog { find(:link_or_button, "New") }
  end

  def open_listing_row_action(row_text, name)
    open_listing_dialog { find("tr", text: row_text).find(:link_or_button, name) }
  end

  def submit_open_dialog(name)
    dialog = find("dialog[open]")
    page.execute_script("arguments[0].click()", dialog.find(:link_or_button, name))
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
