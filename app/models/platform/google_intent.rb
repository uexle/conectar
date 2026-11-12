# A tenant's request to sign someone in with Google (ADR 0011). Created by the tenant, spent by the
# one callback of the apex. Only the digest of the token is stored; the token travels as a
# temporary reference and is claimed atomically, so it opens one flow at most.
class Platform::GoogleIntent < ApplicationRecord
  include OneUseIntent

  TTL = 10.minutes
  PURPOSES = %w[ sign_in ].freeze

  class << self
    def start(slug:, challenge:, purpose: "sign_in")
      token = new_token
      create!(slug:, purpose:, challenge:, token_digest: digest(token), expires_at: TTL.from_now)
      token
    end

    # The live intent for a token without spending it (the apex entry page).
    def peek(token)
      live.find_by(token_digest: digest(token)) if valid_token?(token)
    end

    # Spends the intent: the record, or nil when the token is unknown, expired or already spent.
    def claim(token)
      intent = peek(token)
      intent if intent && where(id: intent.id).delete_all == 1
    end
  end

  validates :slug, :challenge, presence: true
  validates :purpose, inclusion: { in: PURPOSES }

  def tenant_host
    Tenancy::Host.tenant_hostname(slug)
  end
end
