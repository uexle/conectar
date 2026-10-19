require "test_helper"

class Platform::Identity::ProfileTest < ActiveSupport::TestCase
  def auth(overrides = {})
    claims = { "sub" => "sub-1", "email" => " Ada@Example.com ", "email_verified" => true,
      "given_name" => "Ada", "family_name" => "Lovelace" }.merge(overrides.fetch(:claims, {}))
    OmniAuth::AuthHash.new(
      { provider: "google_oauth2", uid: "sub-1", info: {}, extra: { id_info: claims } }.merge(overrides.except(:claims))
    )
  end

  test "reads the verified claims" do
    profile = Platform::Identity::Profile.from(auth)

    assert_equal "google_oauth2", profile.provider
    assert_equal "sub-1", profile.uid
    assert_equal "ada@example.com", profile.email
    assert profile.email_verified?
    assert_equal [ "Ada", "Lovelace" ], [ profile.first_name, profile.last_name ]
  end

  test "an absent email_verified counts as false" do
    profile = Platform::Identity::Profile.from(auth(claims: { "email_verified" => nil }))

    assert_not profile.email_verified?
  end

  test "only true or the string true verify the email" do
    assert Platform::Identity::Profile.from(auth(claims: { "email_verified" => "true" })).email_verified?
    assert_not Platform::Identity::Profile.from(auth(claims: { "email_verified" => "false" })).email_verified?
    assert_not Platform::Identity::Profile.from(auth(claims: { "email_verified" => 1 })).email_verified?
  end

  test "is refused without the ID token claims" do
    assert_nil Platform::Identity::Profile.from(auth(extra: {}))
    assert_nil Platform::Identity::Profile.from(nil)
  end

  test "is refused when the claims subject differs from the uid" do
    assert_nil Platform::Identity::Profile.from(auth(claims: { "sub" => "sub-2" }))
  end

  test "is refused for an unknown provider or a malformed email" do
    assert_nil Platform::Identity::Profile.from(auth(provider: "other"))
    assert_nil Platform::Identity::Profile.from(auth(claims: { "email" => "a@example.com, b@example.com" }))
    assert_nil Platform::Identity::Profile.from(auth(claims: { "email" => "" }))
  end

  test "falls back for a profile without names" do
    profile = Platform::Identity::Profile.from(auth(claims: { "given_name" => nil, "family_name" => nil }))

    assert_equal "ada", profile.first_name
    assert_equal "-", profile.last_name
  end
end
