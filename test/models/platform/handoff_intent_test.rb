require "test_helper"

class Platform::HandoffIntentTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  setup do
    @session = platform_users(:one).sessions.create!
    @challenge = Authentication::Handoff.challenge_for("browser")
    @start_token = Platform::HandoffIntent.start(session: @session, slug: "acme")
  end

  test "claim checks session, slug and challenge against the binding" do
    assert_nil bind(slug: "other")
    intent_token = bind
    assert_predicate intent_token, :present?
    assert_nil Platform::HandoffIntent.bind(intent_token, slug: "acme", challenge: @challenge)
    assert_nil bind(challenge: Authentication::Handoff.challenge_for("other browser"))

    other_session = @session.platform_user.sessions.create!
    refute claim(intent_token, session: other_session)
    refute claim(intent_token, slug: "other")
    refute claim(intent_token, challenge: Authentication::Handoff.challenge_for("other browser"))
    refute claim(@start_token)
    assert claim(intent_token)
    refute claim(intent_token)
  end

  test "only one of two concurrent bindings and claims succeeds on separate connections" do
    intent_tokens = on_separate_connections { bind }
    assert_equal 1, intent_tokens.compact.size

    results = on_separate_connections { claim(intent_tokens.compact.sole) }
    assert_equal({ true => 1, false => 1 }, results.tally)
  end

  test "both stages expire and purge removes only expired records" do
    intent_token = bind
    expired_start = Platform::HandoffIntent.start(session: @session, slug: "acme")
    travel Platform::HandoffIntent::TTL + 1.second
    fresh_start = Platform::HandoffIntent.start(session: @session, slug: "acme")

    assert_nil Platform::HandoffIntent.bind(expired_start, slug: "acme", challenge: @challenge)
    refute claim(intent_token)
    assert_equal 2, Platform::HandoffIntent.purge_expired
    assert Platform::HandoffIntent.bind(fresh_start, slug: "acme", challenge: @challenge)
  end

  test "revoking the session removes its pending handoffs" do
    other = @session.platform_user.sessions.create!
    Platform::HandoffIntent.start(session: other, slug: "acme")

    assert_difference "Platform::HandoffIntent.count", -1 do
      @session.destroy!
    end
    assert_equal other.id, Platform::HandoffIntent.sole.platform_session_id
  end

  private

  def bind(slug: "acme", challenge: @challenge)
    Platform::HandoffIntent.bind(@start_token, slug:, challenge:)
  end

  def claim(intent_token, session: @session, slug: "acme", challenge: @challenge)
    Platform::HandoffIntent.claim(intent_token, session:, slug:, challenge:)
  end

  def on_separate_connections
    ready = Queue.new
    start = Queue.new
    contenders = Array.new(2) do
      Thread.new do
        Platform::HandoffIntent.with_connection do |connection|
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
