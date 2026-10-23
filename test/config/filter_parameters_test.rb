require "test_helper"

class FilterParametersTest < ActiveSupport::TestCase
  test "the email code and its digest are filtered from logs" do
    filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)

    assert_equal "[FILTERED]", filter.filter("code" => "123456")["code"]
    assert_equal "[FILTERED]", filter.filter("code_digest" => "abc")["code_digest"]
    assert_equal "keep", filter.filter("country_code" => "keep")["country_code"]
  end

  test "records filter the digest from inspect" do
    code = Platform::EmailCode.issue(platform_users(:one), purpose: :verify_email)

    assert_no_match Platform::EmailCode.last.code_digest, Platform::EmailCode.last.inspect
    assert_no_match code, Platform::EmailCode.last.inspect
  end
end
