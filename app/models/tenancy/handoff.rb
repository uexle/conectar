class Tenancy::Handoff
  TTL = 30.seconds
  VERIFIER_TTL = 10.minutes
  CHALLENGE_FORMAT = /\A[0-9a-f]{64}\z/
  EMPTY_CHALLENGE = Digest::SHA256.hexdigest("").freeze
  PURPOSE = "tenant-handoff"
  KEY_SALT = "tenant-handoff:v1"
  CIPHER = "aes-256-gcm"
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

    def verify(token, slug:, verifier:)
      claims = decrypt(token)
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

    def decrypt(token)
      input = token.is_a?(String) && token.bytesize <= MAX_TOKEN_BYTES ? token : ""
      claims = encryptor.decrypt_and_verify(input, purpose: PURPOSE)
      claims if claims && claims["origin"] == "portal"
    rescue ActiveSupport::MessageEncryptor::InvalidMessage
      nil
    end

    def encryptor
      key = Rails.application.key_generator.generate_key(KEY_SALT, ActiveSupport::MessageEncryptor.key_len(CIPHER))
      ActiveSupport::MessageEncryptor.new(key, cipher: CIPHER, serializer: JSON)
    end
  end
end
