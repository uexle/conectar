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
    token = Authentication::Handoff.issue_google(purpose: "sign_in", slug: "acme", sub: "sub-1", email: @email, email_verified: true, challenge: @challenge)
    claims, reason = Authentication::Handoff.verify(token, slug: "acme", verifier: @verifier, origin: "google")

    assert_nil reason
    assert_equal [ "acme", "sub-1", @email, true, "google" ], claims.values_at("slug", "sub", "email", "email_verified", "origin")
    refute_includes token, "sub-1"
    assert_equal [ nil, :invalid_token ], Authentication::Handoff.verify(token, slug: "acme", verifier: @verifier)
    assert_equal [ nil, :invalid_token ], Authentication::Handoff.verify(token, slug: "other", verifier: @verifier, origin: "google")

    portal = Authentication::Handoff.issue(slug: "acme", email: @email, challenge: @challenge)
    assert_equal [ nil, :invalid_token ], Authentication::Handoff.verify(portal, slug: "acme", verifier: @verifier, origin: "google")
  end

  test "each Google proof takes exactly the fields of its purpose and an unknown purpose raises" do
    sign_in = { sub: "sub-1", email: @email, email_verified: true }
    connect = { sub: "sub-1", session_id: 1, user_id: 2 }

    assert_raises(ArgumentError) { Authentication::Handoff.issue_google(purpose: "sign_in", slug: "acme", challenge: @challenge, **connect) }
    assert_raises(ArgumentError) { Authentication::Handoff.issue_google(purpose: "connect", slug: "acme", challenge: @challenge, **sign_in) }
    assert_raises(ArgumentError) { Authentication::Handoff.issue_google(purpose: "connect", slug: "acme", challenge: @challenge, **connect, email: @email) }
    assert_raises(ArgumentError) { Authentication::Handoff.issue_google(purpose: "sign_in", slug: "acme", challenge: @challenge, sub: "sub-1") }
    [ "link", :sign_in, nil ].each do |purpose|
      assert_raises(ArgumentError) { Authentication::Handoff.issue_google(purpose:, slug: "acme", challenge: @challenge, **sign_in) }
    end
  end

  test "the sign-up proof takes the email and the names, and opens only as a sign-up" do
    sign_up = { sub: "sub-1", email: @email, email_verified: true, first_name: "Ada", last_name: "Lovelace" }
    assert_includes Authentication::ProviderPurpose::ALL.keys, "sign_up"
    assert_raises(ArgumentError) { Authentication::Handoff.issue_google(purpose: "sign_up", slug: "acme", challenge: @challenge, **sign_up.except(:last_name)) }
    assert_raises(ArgumentError) { Authentication::Handoff.issue_google(purpose: "sign_up", slug: "acme", challenge: @challenge, **sign_up, user_id: 1) }
    assert_raises(ArgumentError) { Authentication::Handoff.issue_google(purpose: "sign_in", slug: "acme", challenge: @challenge, **sign_up) }

    token = Authentication::Handoff.issue_google(purpose: "sign_up", slug: "acme", challenge: @challenge, **sign_up)
    claims, reason = Authentication::Handoff.verify(token, slug: "acme", verifier: @verifier, origin: "google_sign_up")
    assert_nil reason
    assert_equal [ "sub-1", @email, true, "Ada", "Lovelace", "google_sign_up" ], claims.values_at("sub", "email", "email_verified", "first_name", "last_name", "origin")
    %w[ google google_connect portal ].each do |origin|
      assert_equal [ nil, :invalid_token ], Authentication::Handoff.verify(token, slug: "acme", verifier: @verifier, origin:)
    end
    assert_equal [ nil, :invalid_token ], Authentication::Handoff.verify(token, slug: "other", verifier: @verifier, origin: "google_sign_up")
    assert_nil Authentication::Handoff.verify_intent(token)

    sign_in = Authentication::Handoff.issue_google(purpose: "sign_in", slug: "acme", challenge: @challenge, sub: "sub-1", email: @email, email_verified: true)
    connect = Authentication::Handoff.issue_google(purpose: "connect", slug: "acme", challenge: @challenge, sub: "sub-1", session_id: 1, user_id: 2)
    [ sign_in, connect ].each do |other|
      assert_equal [ nil, :invalid_token ], Authentication::Handoff.verify(other, slug: "acme", verifier: @verifier, origin: "google_sign_up")
    end
    intent = Authentication::Handoff.issue_intent(slug: "acme", challenge: @challenge, purpose: "sign_up")
    assert_equal "sign_up", Authentication::Handoff.verify_intent(intent)["purpose"]
  end

  test "Google proofs keep the purposes and the format of before, in both directions" do
    encryptor = Authentication::Handoff.send(:encryptor)
    expires_at = 30.seconds.from_now.to_f
    before = {
      "google" => { "jti" => SecureRandom.uuid, "slug" => "acme", "sub" => "sub-1", "email" => @email, "email_verified" => true,
        "challenge" => @challenge, "origin" => "google", "expires_at" => expires_at },
      "google_connect" => { "jti" => SecureRandom.uuid, "slug" => "acme", "sub" => "sub-1", "session_id" => 1, "user_id" => 2,
        "challenge" => @challenge, "origin" => "google_connect", "expires_at" => expires_at }
    }
    now = {
      "google" => Authentication::Handoff.issue_google(purpose: "sign_in", slug: "acme", challenge: @challenge, sub: "sub-1", email: @email, email_verified: true),
      "google_connect" => Authentication::Handoff.issue_google(purpose: "connect", slug: "acme", challenge: @challenge, sub: "sub-1", session_id: 1, user_id: 2)
    }

    before.each do |origin, claims|
      old_token = encryptor.encrypt_and_sign(claims, purpose: "tenant-handoff:#{origin}:acme")
      assert_equal claims, Authentication::Handoff.verify(old_token, slug: "acme", verifier: @verifier, origin:).first

      new_claims = encryptor.decrypt_and_verify(now.fetch(origin), purpose: "tenant-handoff:#{origin}:acme")
      assert_equal claims.keys, new_claims.keys
      assert_equal claims.except("jti", "expires_at"), new_claims.except("jti", "expires_at")
    end
    assert_equal [ nil, :invalid_token ], Authentication::Handoff.verify(now["google"], slug: "acme", verifier: @verifier, origin: "google_connect")
    assert_equal [ nil, :invalid_token ], Authentication::Handoff.verify(now["google_connect"], slug: "acme", verifier: @verifier, origin: "google")
  end

  test "proofs and intents sealed by hand with today's literals open in the registry's code, each only in its own origin" do
    key = Rails.application.key_generator.generate_key("tenant-handoff:v1", ActiveSupport::MessageEncryptor.key_len("aes-256-gcm"))
    encryptor = ActiveSupport::MessageEncryptor.new(key, cipher: "aes-256-gcm", serializer: JSON)
    common = { "jti" => SecureRandom.uuid, "slug" => "acme", "challenge" => @challenge, "expires_at" => 30.seconds.from_now.to_f }
    sealed = {
      "portal" => [ "tenant-handoff", { "email" => @email } ],
      "google" => [ "tenant-handoff:google:acme", { "sub" => "sub-1", "email" => @email, "email_verified" => true } ],
      "google_connect" => [ "tenant-handoff:google_connect:acme", { "sub" => "sub-1", "session_id" => 1, "user_id" => 2 } ],
      "google_sign_up" => [ "tenant-handoff:google_sign_up:acme",
        { "sub" => "sub-1", "email" => @email, "email_verified" => true, "first_name" => "Ada", "last_name" => "Lovelace" } ]
    }.to_h do |origin, (purpose, fields)|
      claims = common.merge(fields, "origin" => origin, "jti" => SecureRandom.uuid)
      [ origin, [ claims, encryptor.encrypt_and_sign(claims, purpose:) ] ]
    end

    sealed.each do |origin, (claims, token)|
      assert_equal [ claims, nil ], Authentication::Handoff.verify(token, slug: "acme", verifier: @verifier, origin:)
      (sealed.keys - [ origin ]).each do |other|
        assert_equal [ nil, :invalid_token ], Authentication::Handoff.verify(token, slug: "acme", verifier: @verifier, origin: other)
      end
    end

    intent = ->(purpose, **ids) do
      encryptor.encrypt_and_sign({ "slug" => "acme", "challenge" => @challenge, "purpose" => purpose, "session_id" => nil, "user_id" => nil,
        "origin" => "intent", "expires_at" => 10.minutes.from_now.to_f }.merge(ids.stringify_keys), purpose: "tenant-handoff:intent")
    end
    %w[ sign_in sign_up ].each { |purpose| assert_equal purpose, Authentication::Handoff.verify_intent(intent.(purpose))["purpose"] }
    assert_equal [ 1, 2 ], Authentication::Handoff.verify_intent(intent.("connect", session_id: 1, user_id: 2)).values_at("session_id", "user_id")
    assert_nil Authentication::Handoff.verify_intent(intent.("connect"))
    assert_nil Authentication::Handoff.verify_intent(intent.("connect", session_id: "1", user_id: 2))
    assert_nil Authentication::Handoff.verify_intent(intent.("link"))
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
    assert_nil Authentication::Handoff.verify_intent(Authentication::Handoff.issue_google(purpose: "sign_in", slug: "acme", sub: "s", email: @email, email_verified: true, challenge: @challenge))
    assert_equal [ nil, :invalid_token ], Authentication::Handoff.verify(token, slug: "acme", verifier: @verifier)
    assert_equal [ nil, :invalid_token ], Authentication::Handoff.verify(token, slug: "acme", verifier: @verifier, origin: "google")
  end

  private

  def verify(token)
    Authentication::Handoff.verify(token, slug: "acme", verifier: @verifier)
  end
end
