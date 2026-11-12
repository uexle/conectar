require "test_helper"

class Platform::GoogleIntentTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  setup { @challenge = Tenancy::Handoff.challenge_for("browser") }
  teardown { Platform::GoogleIntent.delete_all }

  test "stores the digest, never the token, and peek does not spend it" do
    token = Platform::GoogleIntent.start(slug: "acme", challenge: @challenge)

    assert_not_includes Platform::GoogleIntent.pluck(:token_digest), token
    assert_equal %w[ acme sign_in ], Platform::GoogleIntent.peek(token).values_at(:slug, :purpose)
    assert Platform::GoogleIntent.peek(token)
  end

  test "claim spends the intent once" do
    token = Platform::GoogleIntent.start(slug: "acme", challenge: @challenge)

    intent = Platform::GoogleIntent.claim(token)
    assert_equal [ "acme", @challenge ], intent.values_at(:slug, :challenge)
    assert_nil Platform::GoogleIntent.claim(token)
    assert_nil Platform::GoogleIntent.peek(token)
  end

  test "only one of two concurrent claims succeeds on separate connections" do
    token = Platform::GoogleIntent.start(slug: "acme", challenge: @challenge)

    claimed = on_separate_connections { Platform::GoogleIntent.claim(token) }

    assert_equal 1, claimed.compact.size
  end

  test "an expired, malformed or unknown token claims nothing" do
    token = Platform::GoogleIntent.start(slug: "acme", challenge: @challenge)
    travel Platform::GoogleIntent::TTL + 1.second

    assert_nil Platform::GoogleIntent.claim(token)
    assert_nil Platform::GoogleIntent.claim("x")
    assert_nil Platform::GoogleIntent.claim({ "a" => "b" })
    assert_nil Platform::GoogleIntent.claim(nil)
    assert_equal 1, Platform::GoogleIntent.purge_expired
  end

  private

  def on_separate_connections
    ready = Queue.new
    start = Queue.new
    contenders = Array.new(2) do
      Thread.new do
        Platform::GoogleIntent.with_connection do |connection|
          ready << connection.object_id
          start.pop
          yield
        end
      end
    end

    assert_not_equal ready.pop(timeout: 5), ready.pop(timeout: 5)
    2.times { start << true }
    contenders.map(&:value)
  ensure
    contenders&.each { |thread| thread.kill if thread.alive? }
    contenders&.each(&:join)
  end
end
