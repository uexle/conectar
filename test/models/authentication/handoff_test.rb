require "test_helper"

class Authentication::HandoffTest < ActiveSupport::TestCase
  setup do
    @verifier = SecureRandom.hex(32)
    @challenge = Authentication::Handoff.challenge_for(@verifier)
    @email = "one@example.com"
  end

  test "encrypts the portal proof with a fresh jti and a 30 second lifetime" do
    freeze_time do
      token = Authentication::Handoff.issue(slug: "acme", email: @email, challenge: @challenge)
      claims, reason = verify(token)

      assert_nil reason
      assert_equal [ "acme", @email, @challenge, "portal", 30.seconds.from_now.to_f ],
        claims.values_at("slug", "email", "challenge", "origin", "expires_at")
      assert_match(/\A[0-9a-f-]{36}\z/, claims.fetch("jti"))
      assert_not_equal claims.fetch("jti"), verify(Authentication::Handoff.issue(slug: "acme", email: @email, challenge: @challenge)).first.fetch("jti")
      refute_includes token, @email
      refute_includes token, @challenge

      travel 29.seconds
      assert_nil verify(token).last
      travel 1.second
      assert_equal [ nil, :expired ], verify(token)
    end
  end

  test "rejects a proof with another purpose or origin and rejects a changed ciphertext" do
    encryptor = Authentication::Handoff.send(:encryptor)
    valid = Authentication::Handoff.issue(slug: "acme", email: @email, challenge: @challenge)
    claims, = verify(valid)
    tampered = valid.dup
    tampered[0] = tampered[0] == "a" ? "b" : "a"

    assert_equal [ nil, :invalid_token ], verify(tampered)
    assert_equal [ nil, :invalid_token ], verify(encryptor.encrypt_and_sign(claims, purpose: "other-purpose"))
    assert_equal [ nil, :invalid_token ], verify(encryptor.encrypt_and_sign(claims.merge("origin" => "other"), purpose: Authentication::Handoff::PURPOSE))
  end

  test "the Google proof has its own origin and a purpose that names the tenant" do
    token = Authentication::Handoff.issue_google(slug: "acme", sub: "sub-1", email: @email, email_verified: true, challenge: @challenge)
    claims, reason = Authentication::Handoff.verify(token, slug: "acme", verifier: @verifier, origin: "google")

    assert_nil reason
    assert_equal [ "acme", "sub-1", @email, true, "google" ], claims.values_at("slug", "sub", "email", "email_verified", "origin")
    refute_includes token, "sub-1"
    assert_equal [ nil, :invalid_token ], Authentication::Handoff.verify(token, slug: "acme", verifier: @verifier)
    assert_equal [ nil, :invalid_token ], Authentication::Handoff.verify(token, slug: "other", verifier: @verifier, origin: "google")

    portal = Authentication::Handoff.issue(slug: "acme", email: @email, challenge: @challenge)
    assert_equal [ nil, :invalid_token ], Authentication::Handoff.verify(portal, slug: "acme", verifier: @verifier, origin: "google")
  end

  test "the intent is signed, encrypted and lives as long as the verifier" do
    freeze_time do
      token = Authentication::Handoff.issue_intent(slug: "acme", challenge: @challenge)
      claims = Authentication::Handoff.verify_intent(token)

      assert_equal [ "acme", @challenge, "sign_in", "intent", Authentication::Handoff::VERIFIER_TTL.from_now.to_f ],
        claims.values_at("slug", "challenge", "purpose", "origin", "expires_at")
      refute_includes token, @challenge
      assert_operator token.bytesize, :<, 1.kilobyte

      travel Authentication::Handoff::VERIFIER_TTL + 1.second
      assert_nil Authentication::Handoff.verify_intent(token)
    end
  end

  test "an altered, oversized, unknown-purpose or foreign token is no intent" do
    token = Authentication::Handoff.issue_intent(slug: "acme", challenge: @challenge)
    altered = token.dup.tap { |t| t[3] = t[3] == "a" ? "b" : "a" }

    assert_nil Authentication::Handoff.verify_intent(altered)
    assert_nil Authentication::Handoff.verify_intent("a" * (Authentication::Handoff::MAX_TOKEN_BYTES + 1))
    assert_nil Authentication::Handoff.verify_intent(nil)
    assert_nil Authentication::Handoff.verify_intent(Authentication::Handoff.issue_intent(slug: "acme", challenge: @challenge, purpose: "link"))
    assert_nil Authentication::Handoff.verify_intent(Authentication::Handoff.issue_intent(slug: "acme", challenge: "short"))
    assert_nil Authentication::Handoff.verify_intent(Authentication::Handoff.issue(slug: "acme", email: @email, challenge: @challenge))
    assert_nil Authentication::Handoff.verify_intent(Authentication::Handoff.issue_google(slug: "acme", sub: "s", email: @email, email_verified: true, challenge: @challenge))
    assert_equal [ nil, :invalid_token ], Authentication::Handoff.verify(token, slug: "acme", verifier: @verifier)
    assert_equal [ nil, :invalid_token ], Authentication::Handoff.verify(token, slug: "acme", verifier: @verifier, origin: "google")
  end

  private

  def verify(token)
    Authentication::Handoff.verify(token, slug: "acme", verifier: @verifier)
  end
end
