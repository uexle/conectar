require "test_helper"

class Organizations::IdentityTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  setup do
    @creator = platform_users(:one).verify_email!
    provision_organization(@creator, "idtenant")
    provision_organization(platform_users(:two), "idother")
  end

  teardown do
    destroy_tenant "idtenant", "idother"
    Platform::Organization.where(slug: %w[ idtenant idother ]).delete_all
  end

  test "an existing link wins over any change of the email at Google" do
    in_tenant do
      user = verified_user
      user.identities.create!(provider: "google_oauth2", uid: "sub-1")

      assert_equal user, resolve("sub-1", email: "changed@example.com")
      assert_equal user, resolve("sub-1", email: nil, email_verified: nil)
    end
  end

  test "the first link needs a verified local account and the boolean true" do
    in_tenant do
      user = verified_user
      unverified = Organizations::User.create!(first_name: "Bob", last_name: "B", email: "bob@example.com", email_verified_at: nil)

      [ false, nil, "true", 1, "yes" ].each do |claim|
        assert_nil resolve("sub-x", email: user.email, email_verified: claim), "email_verified #{claim.inspect}"
      end
      assert_nil resolve("sub-x", email: "", email_verified: true)
      assert_nil resolve("sub-y", email: unverified.email)
      assert_equal 0, Organizations::Identity.count

      assert_equal user, resolve("sub-1", email: " #{user.email.upcase} ")
      assert_equal [ [ "google_oauth2", "sub-1" ] ], user.identities.pluck(:provider, :uid)
    end
  end

  test "an email without an account creates nothing" do
    in_tenant do
      counts = -> { [ Organizations::User.count, Organizations::Identity.count, Organizations::Membership.count ] }
      before = counts.call

      assert_nil resolve("sub-1", email: "nobody@example.com")
      assert_equal before, counts.call
    end
  end

  test "a sub linked to another user or a second sub for the same account does not replace the link" do
    in_tenant do
      user = verified_user
      other = Organizations::User.create!(first_name: "Bob", last_name: "B", email: "bob@example.com", email_verified_at: Time.current)
      user.identities.create!(provider: "google_oauth2", uid: "sub-1")

      assert_equal user, resolve("sub-1", email: other.email)
      assert_nil resolve("sub-2", email: user.email)
      assert_equal [ "sub-1" ], user.identities.pluck(:uid)
      assert_empty other.identities
    end
  end

  test "the database keeps provider and sub, and user and provider, unique" do
    in_tenant do
      user = verified_user
      other = Organizations::User.create!(first_name: "Bob", last_name: "B", email: "bob@example.com")
      user.identities.create!(provider: "google_oauth2", uid: "sub-1")

      assert_raises(ActiveRecord::RecordNotUnique) { Organizations::Identity.new(user: other, provider: "google_oauth2", uid: "sub-1").save!(validate: false) }
      assert_raises(ActiveRecord::RecordNotUnique) { Organizations::Identity.new(user:, provider: "google_oauth2", uid: "sub-2").save!(validate: false) }
    end
  end

  test "the same sub in another tenant is another link" do
    user = Tenancy::Record.with_tenant("idtenant") { verified_user.tap { |u| u.identities.create!(provider: "google_oauth2", uid: "sub-1") } }

    Tenancy::Record.with_tenant("idother") do
      assert_nil Organizations::Identity.find_by(uid: "sub-1")
      assert_nil resolve("sub-1", email: "nobody@example.com")
    end
    assert user
  end

  private

  def in_tenant(&) = Tenancy::Record.with_tenant("idtenant", &)

  def verified_user
    Organizations::User.find_by!(email: @creator.email)
  end

  def resolve(sub, email:, email_verified: true)
    Organizations::Identity.resolve(sub:, email:, email_verified:)
  end
end
