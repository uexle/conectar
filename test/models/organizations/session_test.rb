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
    destroy_tenant(@slug)
    Platform::Organization.where(slug: @slug).delete_all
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
      token = session.signed_id

      assert_nil Organizations::Session.live_from_signed_id(token)
      assert_nil Organizations::Session.find_by(id: session.id)
    end
  end
end
