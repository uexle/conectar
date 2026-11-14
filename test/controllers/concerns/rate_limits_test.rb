require "test_helper"

class RateLimitsTest < ActiveSupport::TestCase
  class Host
    include RateLimits

    def hit!(...) = hit_rate_limit!(...)
    def reached?(...) = rate_limit_reached?(...)
  end

  setup do
    @previous_cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    @host = Host.new
  end

  teardown { Rails.cache = @previous_cache }

  test "the catalog keeps the documented ceilings and windows" do
    expected = {
      sign_in: 10, sign_up: 10, password_reset: 10, reauthentication: 10, identity: 10,
      google_sign_in_start: 10, google_sign_in_consume: 10, google_sign_up_start: 10, google_sign_up_consume: 10, google_connect_start: 10, google_connect_consume: 10, handoff_start: 10, handoff_issue: 10, handoff_consume: 10,
      email_code_request: 10, email_code_verify: 20, reauthentication_code_request: 10, direct_uploads: 30,
      api_tokens: 10, api_basic_fail: 10, api_basic_ok: 120, api_jwt_invalid: 30, api_jwt_valid: 300,
      api_json_file: 30
    }.to_h { |name, to| [ name, { within: 3.minutes, to: } ] }.merge(
      email_code_cooldown: { within: 60.seconds, to: 1 },
      email_code_hourly: { within: 1.hour, to: 5 }
    )

    assert_equal expected, RateLimits::LIMITS
  end

  test "hit_rate_limit! is false up to the ceiling and true past it" do
    results = 6.times.map { @host.hit!(:email_code_hourly, by: "a") }

    assert_equal [ false ] * 5 + [ true ], results
  end

  test "rate_limit_reached? reads the ceiling without counting" do
    9.times { @host.hit!(:api_basic_fail, by: "1.2.3.4") }
    3.times { assert_not @host.reached?(:api_basic_fail, by: "1.2.3.4") }

    @host.hit!(:api_basic_fail, by: "1.2.3.4")

    assert @host.reached?(:api_basic_fail, by: "1.2.3.4")
  end

  test "counts apart by name and by key" do
    @host.hit!(:email_code_cooldown, by: "a")

    assert_not @host.hit!(:email_code_cooldown, by: "b")
    assert_not @host.hit!(:email_code_hourly, by: "a")
    assert @host.hit!(:email_code_cooldown, by: "a")
  end

  test "the count starts over after the window and blocked hits do not extend it" do
    @host.hit!(:email_code_cooldown, by: "a")
    travel 59.seconds
    assert @host.hit!(:email_code_cooldown, by: "a")

    travel 2.seconds

    assert_not @host.hit!(:email_code_cooldown, by: "a")
  end
end
