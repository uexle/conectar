require "test_helper"

class ContentSecurityPolicyTest < ActionDispatch::IntegrationTest
  test "portal login nonces style-src and script-src without unsafe-inline" do
    get login_url

    assert_response :success
    policy = response.headers["Content-Security-Policy"]
    style_src = directive(policy, "style-src")
    script_src = directive(policy, "script-src")

    assert_match(/'nonce-[^']+'/, style_src)
    assert_match(/'nonce-[^']+'/, script_src)
    assert_equal nonce_value(script_src), nonce_value(style_src)
    assert_no_match(/unsafe-inline/, style_src)
  end

  private
    def directive(policy, name)
      policy.split(";").map(&:strip).find { |part| part.start_with?("#{name} ") }
    end

    def nonce_value(directive)
      directive[/nonce-([^']+)/, 1]
    end
end
