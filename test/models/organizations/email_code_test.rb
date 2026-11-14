require "test_helper"

class Organizations::EmailCodeTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  setup do
    @slug = "codes#{SecureRandom.hex(4)}"
    @other_slug = "other#{SecureRandom.hex(4)}"
    provision_organization(platform_users(:one), @slug)
    provision_organization(platform_users(:two), @other_slug)
  end

  teardown do
    destroy_tenant(@slug, @other_slug)
    Platform::EmailCode.delete_all
    Platform::Organization.where(slug: [ @slug, @other_slug ]).delete_all
  end

  test "issues and verifies a code once inside the tenant" do
    Tenancy::Record.with_tenant(@slug) do
      user = Organizations::User.find_by!(email: platform_users(:one).email)
      code = user.issue_email_code(purpose: :verify_email)

      assert_not_equal code, Organizations::EmailCode.last.code_digest
      assert user.verify_email_with_code(code)
      assert_predicate user.reload, :email_verified?
      assert_not Organizations::EmailCode.verify(user, purpose: :verify_email, code:)
    end
  end

  test "a sign up code has no user yet; the other purposes still need one" do
    Tenancy::Record.with_tenant(@slug) do
      code = Organizations::EmailCode.issue(purpose: :sign_up, email: "new@example.com", nonce: "n", payload: { first_name: "Ada" })

      record = Organizations::EmailCode.sign_up.find_by!(email: "new@example.com")
      assert_nil record.user_id
      assert_equal({ "first_name" => "Ada" }, record.payload)
      assert_not Organizations::EmailCode.verify(purpose: :sign_up, email: "new@example.com", code:, nonce: "other")
      assert Organizations::EmailCode.verify(purpose: :sign_up, email: "new@example.com", code: Organizations::EmailCode.issue(purpose: :sign_up, email: "new@example.com", nonce: "n"), nonce: "n")

      %i[ sign_in verify_email reauthenticate ].each do |purpose|
        assert_raises(ActiveRecord::RecordInvalid) { Organizations::EmailCode.issue(purpose:, email: "new@example.com") }
      end
    end
    Tenancy::Record.with_tenant(@other_slug) { assert_equal 0, Organizations::EmailCode.count }
  end

  test "a sign in code is bound to the nonce and redeems once" do
    Tenancy::Record.with_tenant(@slug) do
      user = Organizations::User.find_by!(email: platform_users(:one).email)
      code = user.issue_email_code(purpose: :sign_in, nonce: "browser-a")

      assert_not user.sign_in_with_email_code(code, nonce: "browser-b")
      assert user.sign_in_with_email_code(code, nonce: "browser-a")
      assert_not user.sign_in_with_email_code(code, nonce: "browser-a")
      assert_predicate user.reload, :email_verified?
    end
  end

  test "five wrong attempts burn the code" do
    Tenancy::Record.with_tenant(@slug) do
      user = Organizations::User.find_by!(email: platform_users(:one).email)
      code = user.issue_email_code(purpose: :verify_email)
      wrong = code == "000000" ? "000001" : "000000"

      5.times { assert_not user.verify_email_with_code(wrong) }

      assert_not user.verify_email_with_code(code)
      assert_not_predicate user.reload, :email_verified?
    end
  end

  test "a code of another tenant never validates" do
    code = Tenancy::Record.with_tenant(@slug) do
      Organizations::User.find_by!(email: platform_users(:one).email).issue_email_code(purpose: :verify_email)
    end

    Tenancy::Record.with_tenant(@other_slug) do
      other = Organizations::User.find_by!(email: platform_users(:two).email)
      assert_equal 0, Organizations::EmailCode.count
      assert_not other.verify_email_with_code(code)
    end
  end

  test "a portal code does not validate in the tenant table" do
    code = Platform::EmailCode.issue(platform_users(:one), purpose: :verify_email)

    Tenancy::Record.with_tenant(@slug) do
      user = Organizations::User.find_by!(email: platform_users(:one).email)
      assert_not user.verify_email_with_code(code)
    end
  end
end
