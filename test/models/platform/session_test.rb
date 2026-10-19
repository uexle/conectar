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

  test "is no longer recently authenticated after ten minutes" do
    session = @user.sessions.create!(authenticated_at: 11.minutes.ago)

    assert_not_predicate session, :recently_authenticated?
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
end
