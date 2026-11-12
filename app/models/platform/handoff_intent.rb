class Platform::HandoffIntent < ApplicationRecord
  TTL = 10.minutes
  TOKEN_FORMAT = /\A[0-9a-f]{64}\z/

  belongs_to :platform_session, class_name: "Platform::Session"

  scope :live, -> { where.not(expires_at: ..Time.current) }

  class << self
    def start(session:, slug:)
      token = SecureRandom.hex(32)
      create!(platform_session: session, slug:, start_token_digest: digest(token), expires_at: TTL.from_now)
      token
    end

    def bind(start_token, slug:, challenge:)
      return unless valid_token?(start_token) && valid_challenge?(challenge)

      intent_token = SecureRandom.hex(32)
      updated = live.where(slug:, start_token_digest: digest(start_token), intent_token_digest: nil)
        .update_all(intent_token_digest: digest(intent_token), challenge:)
      intent_token if updated == 1
    end

    def claim(intent_token, session:, slug:, challenge:)
      return false unless valid_token?(intent_token) && valid_challenge?(challenge)

      live.where(platform_session: session, slug:, intent_token_digest: digest(intent_token), challenge:).delete_all == 1
    end

    def purge_expired
      where(expires_at: ..Time.current).delete_all
    end

    private

    def valid_token?(token)
      token.is_a?(String) && TOKEN_FORMAT.match?(token)
    end

    def valid_challenge?(challenge)
      challenge.is_a?(String) && Authentication::Handoff::CHALLENGE_FORMAT.match?(challenge)
    end

    def digest(token)
      Digest::SHA256.hexdigest(token)
    end
  end
end
