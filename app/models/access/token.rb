class Access::Token
  TTL = 1.hour
  LEEWAY = 30.seconds
  ALG = "HS256"

  def self.issue(user)
    encode(
      "sub" => user.id.to_s,
      "tenant" => Tenancy::Record.current_tenant,
      "exp" => TTL.from_now.to_i
    )
  end

  def self.verify(jwt)
    claims = decode(jwt)
    return unless claims
    return unless claims["tenant"] == Tenancy::Record.current_tenant
    return unless claims["sub"].is_a?(String) && claims["sub"].match?(/\A\d+\z/)

    Organizations::User.find_by(id: claims["sub"])
  end

  def self.encode(payload)
    header = b64({ "alg" => ALG, "typ" => "JWT" }.to_json)
    body = b64(payload.to_json)
    signing = "#{header}.#{body}"
    "#{signing}.#{b64(hmac(signing))}"
  end

  def self.decode(jwt)
    header_b64, payload_b64, signature_b64 = jwt.to_s.split(".", 3)
    return if header_b64.blank? || payload_b64.blank? || signature_b64.blank?

    header = parse_json(unb64(header_b64))
    return unless header.is_a?(Hash) && header["alg"] == ALG
    return unless header["typ"].nil? || header["typ"] == "JWT"

    signing = "#{header_b64}.#{payload_b64}"
    expected = b64(hmac(signing))
    return unless signature_b64.bytesize == expected.bytesize
    return unless ActiveSupport::SecurityUtils.secure_compare(expected, signature_b64)

    payload = parse_json(unb64(payload_b64))
    return unless payload.is_a?(Hash)
    return unless unexpired?(payload["exp"])

    payload
  end
  private_class_method :decode

  def self.unexpired?(exp)
    exp.is_a?(Integer) && Time.now.to_i <= exp + LEEWAY.to_i
  end
  private_class_method :unexpired?

  def self.hmac(input)
    OpenSSL::HMAC.digest("SHA256", Rails.application.secret_key_base, input)
  end
  private_class_method :hmac

  def self.b64(raw)
    Base64.urlsafe_encode64(raw, padding: false)
  end
  private_class_method :b64

  def self.unb64(str)
    padded = str.to_s + ("=" * ((4 - str.to_s.length % 4) % 4))
    Base64.urlsafe_decode64(padded)
  rescue ArgumentError
    nil
  end
  private_class_method :unb64

  def self.parse_json(raw)
    JSON.parse(raw) if raw
  rescue JSON::ParserError, TypeError
    nil
  end
  private_class_method :parse_json
end
