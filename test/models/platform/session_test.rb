require "test_helper"

class Platform::SessionTest < ActiveSupport::TestCase
  setup { @user = platform_users(:one) }

  test "sets last_seen_at on create" do
    session = @user.sessions.create!

    assert_not_nil session.last_seen_at
  end

  test "sets authenticated_at on create and counts it as recent" do
    session = @user.sessions.create!

    assert_not_nil session.authenticated_at
    assert_predicate session, :recently_authenticated?
  end

  test "recent authentication boundary sits at ten minutes" do
    freeze_time do
      assert_predicate @user.sessions.create!(authenticated_at: 9.minutes.ago + 59.seconds), :recently_authenticated?
      assert_not_predicate @user.sessions.create!(authenticated_at: 10.minutes.ago - 1.second), :recently_authenticated?
    end
  end

  test "keeps only the readable part of a huge user agent" do
    session = @user.sessions.create!(user_agent: "a" * 5000)

    assert_equal Authentication::SessionLifecycle::USER_AGENT_LIMIT, session.reload.user_agent.length
  end

  test "reauthenticate! makes an old authentication recent again" do
    session = @user.sessions.create!(authenticated_at: 1.hour.ago)

    session.reauthenticate!

    assert_predicate session.reload, :recently_authenticated?
  end

  test "expired when past absolute ttl" do
    session = @user.sessions.create!(created_at: 15.days.ago, last_seen_at: Time.current)

    assert session.expired?
  end

  test "expired when past idle ttl" do
    session = @user.sessions.create!(created_at: 1.day.ago, last_seen_at: 8.days.ago)

    assert session.expired?
  end

  test "live within ttl and idle windows" do
    session = @user.sessions.create!(created_at: 1.day.ago, last_seen_at: 1.hour.ago)

    refute session.expired?
  end

  test "live_from_signed_id destroys an expired session" do
    session = @user.sessions.create!(created_at: 15.days.ago, last_seen_at: Time.current)
    token = session.signed_id

    assert_nil Platform::Session.live_from_signed_id(token)
    assert_nil Platform::Session.find_by(id: session.id)
  end

  test "record_activity! advances last_seen_at after the throttle window" do
    session = @user.sessions.create!(last_seen_at: 2.minutes.ago)
    before = session.last_seen_at

    session.record_activity!

    assert session.reload.last_seen_at > before
  end

  test "live excludes sessions past the absolute ttl or idle window and orders by activity" do
    fresh = @user.sessions.create!(last_seen_at: 1.hour.ago)
    recent = @user.sessions.create!(last_seen_at: 1.minute.ago)
    @user.sessions.create!(created_at: 15.days.ago, last_seen_at: Time.current)
    @user.sessions.create!(last_seen_at: 8.days.ago)

    assert_equal [ recent, fresh ], @user.sessions.live.by_activity.to_a
  end

  test "revoking a session does not touch another user's" do
    other = platform_users(:two).sessions.create!

    @user.sessions.create!.destroy

    assert Platform::Session.exists?(other.id)
  end
end
