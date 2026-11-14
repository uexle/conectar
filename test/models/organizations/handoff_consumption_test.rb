require "test_helper"

class Organizations::HandoffConsumptionTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  setup { Tenancy::Record.create_tenant("handoffrace") }
  teardown { destroy_tenant "handoffrace" }

  test "only one of two simultaneous claims on separate SQLite connections succeeds" do
    jti = SecureRandom.uuid
    expires_at = 30.seconds.from_now
    ready = Queue.new
    begin_claim = Queue.new
    contenders = Array.new(2) do
      Thread.new do
        Tenancy::Record.with_tenant("handoffrace") do
          Organizations::HandoffConsumption.with_connection do |connection|
            ready << connection.object_id
            begin_claim.pop
            Organizations::HandoffConsumption.claim(jti, expires_at:)
          end
        end
      end
    end

    assert_not_equal ready.pop(timeout: 5), ready.pop(timeout: 5)
    2.times { begin_claim << true }
    assert_equal({ true => 1, false => 1 }, contenders.map(&:value).tally)
    assert_equal [ jti ], Tenancy::Record.with_tenant("handoffrace") { Organizations::HandoffConsumption.pluck(:jti) }
  ensure
    contenders&.each { |thread| thread.kill if thread.alive? }
    contenders&.each(&:join)
  end

  test "a rejected proof never leaves a consumption" do
    Tenancy::Record.with_tenant("handoffrace") do
      assert_no_difference "Organizations::HandoffConsumption.count" do
        refute Organizations::HandoffConsumption.claim(nil, expires_at: nil)
      end
    end
  end
end
