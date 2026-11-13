class Authentication::Handoff
  TTL = 30.seconds
  VERIFIER_TTL = 10.minutes
  CHALLENGE_FORMAT = /\A[0-9a-f]{64}\z/
  EMPTY_CHALLENGE = Digest::SHA256.hexdigest("").freeze
  PURPOSE = "tenant-handoff"
  KEY_SALT = "tenant-handoff:v1"
  CIPHER = "aes-256-gcm"
  INTENT_PURPOSE = "tenant-handoff:intent"
  # Intent purpose => [ origin of its proof, fields of its proof ].
  GOOGLE_PROOFS = {
    "sign_in" => [ "google", %i[ sub email email_verified ] ],
    "connect" => [ "google_connect", %i[ sub session_id user_id ] ],
    "sign_up" => [ "google_sign_up", %i[ sub email email_verified first_name last_name ] ]
  }.freeze
  INTENT_PURPOSES = GOOGLE_PROOFS.keys.freeze
  MAX_TOKEN_BYTES = 2.kilobytes

  class << self
    def challenge_for(verifier)
      Digest::SHA256.hexdigest(verifier)
    end

    def issue(slug:, email:, challenge:)
      encryptor.encrypt_and_sign(
        { jti: SecureRandom.uuid, slug:, email:, challenge:, origin: "portal", expires_at: TTL.from_now.to_f },
        purpose: PURPOSE
      )
    end

    # The signed return of Google to the tenant (ADR 0011), one per intent purpose, each with its own
    # origin and a cryptographic purpose that names the tenant: a dashboard proof never opens here, and
    # a sign-in, connect or sign-up proof opens only its own consumption. Each purpose takes exactly its
    # fields: signing in, what the provider says about the email; connecting, the session and user
    # that asked, and no email (the link follows the `sub` alone); signing up, the email and the names
    # of the new account. An unknown purpose raises.
    def issue_google(purpose:, slug:, challenge:, **fields)
      origin, names = GOOGLE_PROOFS.fetch(purpose) { raise ArgumentError, "unknown Google purpose: #{purpose.inspect}" }
      raise ArgumentError, "a #{purpose} proof takes #{names.join(", ")}" unless fields.keys.sort == names.sort

      encryptor.encrypt_and_sign(
        { jti: SecureRandom.uuid, slug:, **fields, challenge:, origin:, expires_at: TTL.from_now.to_f },
        purpose: purpose_for(origin, slug)
      )
    end

    # A tenant's request to sign someone in with Google (ADR 0011), signed and not stored: it only
    # carries the slug and the browser's challenge to the apex. Its own cryptographic purpose keeps
    # it from opening as a proof, and a proof from opening as an intent. Single use comes from the
    # OAuth `state` and the `jti` of the proof it ends in; the browser binding, from the verifier.
    # Connecting also names the tenant session and user that asked (`session_id`, `user_id`).
    def issue_intent(slug:, challenge:, purpose: "sign_in", session_id: nil, user_id: nil)
      encryptor.encrypt_and_sign(
        { slug:, challenge:, purpose:, session_id:, user_id:, origin: "intent", expires_at: VERIFIER_TTL.from_now.to_f },
        purpose: INTENT_PURPOSE
      )
    end

    # The claims of a live intent, or nil.
    def verify_intent(token)
      claims = decrypt(token, INTENT_PURPOSE, "intent")
      return unless claims && !expired?(claims) && INTENT_PURPOSES.include?(claims["purpose"])
      return unless claims["slug"].is_a?(String) && claims["challenge"].is_a?(String) && CHALLENGE_FORMAT.match?(claims["challenge"])
      return if claims["purpose"] == "connect" && !claims.values_at("session_id", "user_id").all?(Integer)

      claims
    end

    def verify(token, slug:, verifier:, origin: "portal")
      claims = decrypt(token, purpose_for(origin, slug), origin)
      browser_challenge = challenge_for(verifier.to_s)
      matches_browser = ActiveSupport::SecurityUtils.secure_compare(browser_challenge, claims&.fetch("challenge") || EMPTY_CHALLENGE)

      return [ nil, :invalid_token ] unless claims
      return [ nil, :expired ] if expired?(claims)
      return [ nil, :wrong_tenant ] unless claims["slug"] == slug
      return [ nil, :missing_verifier ] if verifier.blank?
      return [ nil, :wrong_browser ] unless matches_browser

      [ claims, nil ]
    end

    def expired?(claims)
      claims.fetch("expires_at") <= Time.current.to_f
    end

    private

    def decrypt(token, purpose, origin)
      input = token.is_a?(String) && token.bytesize <= MAX_TOKEN_BYTES ? token : ""
      claims = encryptor.decrypt_and_verify(input, purpose:)
      claims if claims && claims["origin"] == origin
    rescue ActiveSupport::MessageEncryptor::InvalidMessage
      nil
    end

    def purpose_for(origin, slug)
      origin == "portal" ? PURPOSE : "#{PURPOSE}:#{origin}:#{slug}"
    end

    def encryptor
      key = Rails.application.key_generator.generate_key(KEY_SALT, ActiveSupport::MessageEncryptor.key_len(CIPHER))
      ActiveSupport::MessageEncryptor.new(key, cipher: CIPHER, serializer: JSON)
    end
  end
end
