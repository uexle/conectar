require "test_helper"

class AccountHelperTest < ActionView::TestCase
  AGENTS = {
    "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0 Safari/537.36" => "Chrome on Windows",
    "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0 Safari/537.36 Edg/126.0" => "Edge on Windows",
    "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15" => "Safari on macOS",
    "Mozilla/5.0 (X11; Linux x86_64; rv:127.0) Gecko/20100101 Firefox/127.0" => "Firefox on Linux",
    "Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1" => "Safari on iOS",
    "Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0 Mobile Safari/537.36" => "Chrome on Android",
    "curl/8.5.0" => "Unknown device",
    "" => "Unknown device"
  }.freeze

  test "names the browser and system from the user agent" do
    AGENTS.each do |agent, label|
      assert_equal label, session_device(Platform::Session.new(user_agent: agent)), agent
    end
    assert_equal "Unknown device", session_device(Platform::Session.new)
  end

  test "never echoes the raw header" do
    assert_equal "Unknown device", session_device(Platform::Session.new(user_agent: "<script>alert(1)</script>"))
  end

  test "reads only the start of an oversized header" do
    agent = "#{'x' * 600}Firefox/1 Linux"

    assert_equal "Unknown device", session_device(Platform::Session.new(user_agent: agent))
  end

  test "code inputs share the attributes and accept overrides" do
    options = code_input_options(placeholder: "000000", maxlength: 7)

    assert_equal 7, options[:maxlength]
    assert_equal "one-time-code", options[:autocomplete]
    assert_equal "numeric", options[:inputmode]
    assert_equal Authentication::OneTimeCode::LENGTH, code_input_options[:maxlength]
  end
end
