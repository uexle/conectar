require "test_helper"

class Audit::BurstTest < ActiveSupport::TestCase
  include ActiveSupport::Testing::TimeHelpers
  include ApiTestHelper

  setup { Platform::AuditEvent.delete_all }
  teardown { Current.reset }

  test "records the first failure and then only at 2, 4, 8, 16 with the running count" do
    with_rate_limit_cache do
      30.times { burst(key: [ "10.0.0.1", "user:1" ]) }
    end

    assert_equal [ 1, 2, 4, 8, 16 ], Platform::AuditEvent.order(:id).map { |event| event.metadata["count"] }
    assert_equal [ "failure" ], Platform::AuditEvent.distinct.pluck(:outcome)
  end

  test "another address or another target counts on its own" do
    with_rate_limit_cache do
      burst(key: [ "10.0.0.1", "user:1" ])
      burst(key: [ "10.0.0.2", "user:1" ])
      burst(key: [ "10.0.0.1", "user:2" ])
    end

    assert_equal 3, Platform::AuditEvent.count
  end

  test "the window ends after three minutes and the next failure is a first again" do
    with_rate_limit_cache do
      3.times { burst(key: [ "10.0.0.1", "user:1" ]) }
      travel 4.minutes
      burst(key: [ "10.0.0.1", "user:1" ])
    end

    assert_equal [ 1, 2, 1 ], Platform::AuditEvent.order(:id).map { |event| event.metadata["count"] }
  end

  test "keeps the extra metadata and the caller's fields" do
    with_rate_limit_cache do
      burst(key: [ "10.0.0.1", "none" ], metadata: { method: "password" })
    end

    assert_equal({ "method" => "password", "count" => 1 }, Platform::AuditEvent.sole.metadata)
  end

  test "an event that cannot be written never raises" do
    with_rate_limit_cache do
      Platform::AuditEvent.singleton_class.define_method(:create!) { |*| raise "disk full" }

      assert_nothing_raised { burst(key: [ "10.0.0.1", "none" ]) }
    end
  ensure
    Platform::AuditEvent.singleton_class.remove_method(:create!)
  end

  private
  def burst(key:, metadata: {})
    Audit::Burst.record(trail: Platform::AuditEvent, action: "session.sign_in_failed", key:, outcome: "failure", actor: nil, metadata:)
  end
end
