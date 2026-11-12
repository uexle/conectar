class Platform::HandoffIntent < ApplicationRecord
  include OneUseIntent

  TTL = 10.minutes

  belongs_to :platform_session, class_name: "Platform::Session"

  class << self
    def start(session:, slug:)
      token = new_token
      create!(platform_session: session, slug:, start_token_digest: digest(token), expires_at: TTL.from_now)
      token
    end

    def bind(start_token, slug:, challenge:)
      return unless valid_token?(start_token) && valid_challenge?(challenge)

      intent_token = new_token
      updated = live.where(slug:, start_token_digest: digest(start_token), intent_token_digest: nil)
        .update_all(intent_token_digest: digest(intent_token), challenge:)
      intent_token if updated == 1
    end

    def claim(intent_token, session:, slug:, challenge:)
      return false unless valid_token?(intent_token) && valid_challenge?(challenge)

      live.where(platform_session: session, slug:, intent_token_digest: digest(intent_token), challenge:).delete_all == 1
    end

    private

    def valid_challenge?(challenge)
      challenge.is_a?(String) && Tenancy::Handoff::CHALLENGE_FORMAT.match?(challenge)
    end
  end
end
