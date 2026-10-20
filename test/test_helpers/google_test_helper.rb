# Google sign-in without network: credentials come from ENV and the provider answer from
# OmniAuth's mock_auth. Everything is restored in teardown (workers reuse the process).
module GoogleTestHelper
  def self.included(base)
    base.setup { OmniAuth.config.test_mode = true }
    base.teardown do
      OmniAuth.config.test_mode = false
      OmniAuth.config.mock_auth[:google_oauth2] = nil
      ENV.delete("GOOGLE_CLIENT_ID")
      ENV.delete("GOOGLE_CLIENT_SECRET")
    end
  end

  def configure_google
    ENV["GOOGLE_CLIENT_ID"] = "test-client.apps.googleusercontent.com"
    ENV["GOOGLE_CLIENT_SECRET"] = "test-secret"
  end

  def mock_google(sub: "google-sub-1", email: "ada@example.com", email_verified: true, given_name: "Ada", family_name: "Lovelace", id_info: {})
    claims = { "sub" => sub, "email" => email, "email_verified" => email_verified,
      "given_name" => given_name, "family_name" => family_name }.compact.merge(id_info.stringify_keys)
    OmniAuth.config.mock_auth[:google_oauth2] = OmniAuth::AuthHash.new(
      provider: "google_oauth2", uid: sub,
      info: { email: email, first_name: given_name, last_name: family_name },
      extra: { id_info: claims }
    )
  end

  def google_callback
    get "/auth/google_oauth2/callback"
  end
end
