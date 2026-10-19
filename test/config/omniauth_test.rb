require "test_helper"

# The strategy is the gem's; what is ours is its configuration. These pin that an ID token for
# another client, another issuer or already expired is rejected, without any network.
class OmniauthConfigTest < ActiveSupport::TestCase
  CLIENT_ID = "test-client.apps.googleusercontent.com"

  def strategy
    OmniAuth::Strategies::GoogleOauth2.new(nil, CLIENT_ID, "secret", jwt_leeway: 0)
  end

  def token(overrides = {})
    claims = { "iss" => "https://accounts.google.com", "aud" => CLIENT_ID, "sub" => "sub-1",
      "exp" => 1.hour.from_now.to_i }.merge(overrides)
    JWT.encode(claims.compact, "ignored", "HS256")
  end

  test "a token for this client and issuer is read" do
    assert_equal "sub-1", strategy.send(:id_token_claims, token)["sub"]
  end

  test "a token for another client is refused" do
    assert_raises(JWT::DecodeError) { strategy.send(:id_token_claims, token("aud" => "another-client")) }
  end

  test "a token from another issuer is refused" do
    assert_raises(JWT::DecodeError) { strategy.send(:id_token_claims, token("iss" => "https://evil.example")) }
  end

  test "an expired token is refused" do
    assert_raises(JWT::DecodeError) { strategy.send(:id_token_claims, token("exp" => 1.minute.ago.to_i)) }
  end

  test "a token without expiry or subject is refused" do
    assert_raises(JWT::DecodeError) { strategy.send(:id_token_claims, token("exp" => nil)) }
    assert_raises(JWT::DecodeError) { strategy.send(:id_token_claims, token("sub" => nil)) }
  end

  test "the uid is the subject, not the email" do
    strategy = self.strategy
    strategy.instance_variable_set(:@raw_info, { "sub" => "sub-1", "email" => "a@example.com" })

    assert_equal "sub-1", strategy.uid
  end

  test "only POST starts the flow and failures never raise out" do
    assert_equal [ :post ], OmniAuth.config.allowed_request_methods
    assert_empty OmniAuth.config.failure_raise_out_environments
    assert_same Rails.logger, OmniAuth.config.logger
  end
end
