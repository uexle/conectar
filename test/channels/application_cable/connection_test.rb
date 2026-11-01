require "test_helper"

class ApplicationCable::ConnectionTest < ActionCable::Connection::TestCase
  include ActionCable::TestHelper, EntryTestHelper

  self.use_transactional_tests = false

  teardown do
    destroy_tenant "modelorg", "otherorg"
    Platform::Organization.where(slug: %w[ modelorg otherorg ]).delete_all
  end

  test "a tenant host connects its own session's user, inside the tenant" do
    seed_tenant
    user, session = Tenancy::Record.with_tenant("modelorg") do
      user = Organizations::User.order(:id).first
      [ user, user.sessions.create! ]
    end
    cookies.signed[:session_token] = session.session_token

    connect env: { "HTTP_HOST" => "modelorg.conectar.localhost" }

    assert_equal "modelorg", connection.current_tenant
    assert_equal user.id, connection.current_user.id
    assert_nil connection.current_platform_user
  end

  test "a tenant host without a live session, or of a tenant that does not exist, is rejected" do
    seed_tenant
    assert_reject_connection { connect env: { "HTTP_HOST" => "modelorg.conectar.localhost" } }

    session = Tenancy::Record.with_tenant("modelorg") { Organizations::User.order(:id).first.sessions.create!(created_at: 15.days.ago) }
    cookies.signed[:session_token] = session.session_token
    assert_reject_connection { connect env: { "HTTP_HOST" => "modelorg.conectar.localhost" } }

    assert_reject_connection { connect env: { "HTTP_HOST" => "nowhere.conectar.localhost" } }
  end

  test "a tenant host rejects the session cookie of another tenant" do
    seed_tenant
    seed_other
    Tenancy::Record.with_tenant("modelorg") { Organizations::User.order(:id).first.sessions.create! }
    session = Tenancy::Record.with_tenant("otherorg") { Organizations::User.order(:id).first.sessions.create! }
    cookies.signed[:session_token] = session.session_token

    assert_reject_connection { connect env: { "HTTP_HOST" => "modelorg.conectar.localhost" } }
  end

  test "a platform session connects off the tenant hosts, and only there" do
    session = platform_users(:one).sessions.create!
    cookies.signed[:session_token] = session.session_token

    connect env: { "HTTP_HOST" => "admin.conectar.localhost" }
    assert_equal platform_users(:one), connection.current_platform_user
    assert_nil connection.current_user

    seed_tenant
    assert_reject_connection { connect env: { "HTTP_HOST" => "modelorg.conectar.localhost" } }
  end

  test "an expired platform session does not connect" do
    session = platform_users(:one).sessions.create!(created_at: 15.days.ago)
    cookies.signed[:session_token] = session.session_token

    assert_reject_connection { connect env: { "HTTP_HOST" => "admin.conectar.localhost" } }
    assert_not Platform::Session.exists?(session.id)
  end

  test "ending a platform session drops the connections of its user, and its cookie no longer connects" do
    session = platform_users(:one).sessions.create!
    cookies.signed[:session_token] = session.session_token
    connect env: { "HTTP_HOST" => "conectar.localhost" }

    assert_broadcast_on(internal_channel, type: "disconnect", reconnect: true) { session.destroy }

    assert_reject_connection { connect env: { "HTTP_HOST" => "conectar.localhost" } }
  end

  test "a platform session found expired drops the connections of its user" do
    session = platform_users(:one).sessions.create!
    cookies.signed[:session_token] = session.session_token
    connect env: { "HTTP_HOST" => "conectar.localhost" }

    session.update_column(:created_at, 15.days.ago)

    assert_broadcast_on(internal_channel, type: "disconnect", reconnect: true) do
      assert_nil Platform::Session.live_from_signed_id(session.session_token)
    end
  end

  test "the session of another platform user leaves the connection alone" do
    session = platform_users(:one).sessions.create!
    cookies.signed[:session_token] = session.session_token
    connect env: { "HTTP_HOST" => "conectar.localhost" }

    assert_no_broadcasts(internal_channel) { platform_users(:two).sessions.create!.destroy }
  end

  test "the next connection of a tab belongs to whoever holds the cookie now" do
    session = platform_users(:one).sessions.create!
    cookies.signed[:session_token] = session.session_token
    connect env: { "HTTP_HOST" => "conectar.localhost" }
    session.destroy

    cookies.signed[:session_token] = platform_users(:two).sessions.create!.session_token
    connect env: { "HTTP_HOST" => "conectar.localhost" }

    assert_equal platform_users(:two), connection.current_platform_user
  end

  test "ending a tenant session drops the connections of its user, not those of another tenant's" do
    seed_tenant
    seed_other
    session = Tenancy::Record.with_tenant("modelorg") { Organizations::User.order(:id).first.sessions.create! }
    cookies.signed[:session_token] = session.session_token
    connect env: { "HTTP_HOST" => "modelorg.conectar.localhost" }

    assert_no_broadcasts(internal_channel) do
      Tenancy::Record.with_tenant("otherorg") { Organizations::User.order(:id).first.sessions.create!(id: session.id).destroy }
    end
    assert_broadcast_on(internal_channel, type: "disconnect", reconnect: true) do
      Tenancy::Record.with_tenant("modelorg") { session.destroy }
    end

    assert_reject_connection { connect env: { "HTTP_HOST" => "modelorg.conectar.localhost" } }
  end

  private
  def internal_channel = "action_cable/#{connection.connection_identifier}"
end
