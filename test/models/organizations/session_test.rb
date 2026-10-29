require "test_helper"

class Organizations::SessionTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  setup do
    @slug = "seslife#{SecureRandom.hex(4)}"
    provision_organization(platform_users(:one), @slug)
    Tenancy::Record.with_tenant(@slug) do
      @user = Organizations::User.find_by!(email: platform_users(:one).email)
    end
  end

  teardown do
    destroy_tenant(@slug, @other_slug)
    Platform::Organization.where(slug: [ @slug, @other_slug ]).delete_all
  end

  test "a session token resumes only in the tenant that issued it" do
    @other_slug = "seslife#{SecureRandom.hex(4)}"
    provision_organization(platform_users(:two), @other_slug)
    token = Tenancy::Record.with_tenant(@slug) { @user.sessions.create!.session_token }
    other = Tenancy::Record.with_tenant(@other_slug) { Organizations::User.order(:id).first.sessions.create! }

    Tenancy::Record.with_tenant(@slug) do
      assert_equal other.id, Organizations::Session.last.id
      assert_equal @user, Organizations::Session.live_from_signed_id(token).organizations_user
    end
    Tenancy::Record.with_tenant(@other_slug) do
      assert_nil Organizations::Session.live_from_signed_id(token)
      assert Organizations::Session.exists?(other.id)
    end
  end

  test "a session token without the tenant resumes nowhere" do
    Tenancy::Record.with_tenant(@slug) do
      session = @user.sessions.create!

      assert_nil Organizations::Session.live_from_signed_id(session.signed_id)
    end
  end

  test "recent authentication window" do
    Tenancy::Record.with_tenant(@slug) do
      fresh = @user.sessions.create!
      stale = @user.sessions.create!(authenticated_at: 11.minutes.ago)

      assert_predicate fresh, :recently_authenticated?
      assert_not_predicate stale, :recently_authenticated?
      stale.reauthenticate!
      assert_predicate stale.reload, :recently_authenticated?
    end
  end

  test "expired when past absolute ttl" do
    Tenancy::Record.with_tenant(@slug) do
      session = @user.sessions.create!(created_at: 15.days.ago, last_seen_at: Time.current)

      assert session.expired?
    end
  end

  test "live_from_signed_id destroys an expired session" do
    Tenancy::Record.with_tenant(@slug) do
      session = @user.sessions.create!(created_at: 1.day.ago, last_seen_at: 8.days.ago)
      token = session.session_token

      assert_nil Organizations::Session.live_from_signed_id(token)
      assert_nil Organizations::Session.find_by(id: session.id)
    end
  end

  test "live excludes sessions past the absolute ttl or idle window" do
    Tenancy::Record.with_tenant(@slug) do
      live = @user.sessions.create!(last_seen_at: 1.hour.ago)
      @user.sessions.create!(created_at: 15.days.ago, last_seen_at: Time.current)
      @user.sessions.create!(last_seen_at: 8.days.ago)

      assert_equal [ live ], @user.sessions.live.to_a
    end
  end
end
