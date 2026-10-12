require "test_helper"

class Access::TokenTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  setup { provision_organization(platform_users(:one), "tokorg") }
  teardown { destroy_tenant "tokorg"; Platform::Organization.where(slug: "tokorg").delete_all }

  test "round trip for a user in the current tenant" do
    Tenancy::Record.with_tenant("tokorg") do
      user = Organizations::User.find_by!(email: platform_users(:one).email)
      assert_equal user, Access::Token.verify(Access::Token.issue(user))
    end
  end

  test "rejects alg none, rs256, missing exp, non-numeric sub, and the wrong tenant" do
    Tenancy::Record.with_tenant("tokorg") do
      user = Organizations::User.find_by!(email: platform_users(:one).email)
      sub = user.id.to_s
      tenant = Tenancy::Record.current_tenant

      assert_nil Access::Token.verify(unsigned_token("none", sub, tenant, 1.hour.from_now.to_i))
      assert_nil Access::Token.verify(signed_with_alg("RS256", "sub" => sub, "tenant" => tenant, "exp" => 1.hour.from_now.to_i))
      assert_nil Access::Token.verify(Access::Token.encode("sub" => sub, "tenant" => tenant))
      assert_nil Access::Token.verify(Access::Token.encode("sub" => "abc", "tenant" => tenant, "exp" => 1.hour.from_now.to_i))
      assert_nil Access::Token.verify(Access::Token.encode("sub" => sub, "tenant" => "other", "exp" => 1.hour.from_now.to_i))
    end
  end

  test "rejects an expired token" do
    Tenancy::Record.with_tenant("tokorg") do
      user = Organizations::User.find_by!(email: platform_users(:one).email)
      jwt = Access::Token.encode(
        "sub" => user.id.to_s,
        "tenant" => "tokorg",
        "exp" => 2.hours.ago.to_i
      )
      assert_nil Access::Token.verify(jwt)
    end
  end

  private
  def unsigned_token(alg, sub, tenant, exp)
    header = Base64.urlsafe_encode64({ alg:, typ: "JWT" }.to_json, padding: false)
    payload = Base64.urlsafe_encode64({ sub:, tenant:, exp: }.to_json, padding: false)
    "#{header}.#{payload}."
  end

  def signed_with_alg(alg, payload)
    header = Base64.urlsafe_encode64({ "alg" => alg, "typ" => "JWT" }.to_json, padding: false)
    body = Base64.urlsafe_encode64(payload.to_json, padding: false)
    signing = "#{header}.#{body}"
    digest = OpenSSL::HMAC.digest("SHA256", Rails.application.secret_key_base, signing)
    "#{signing}.#{Base64.urlsafe_encode64(digest, padding: false)}"
  end
end
