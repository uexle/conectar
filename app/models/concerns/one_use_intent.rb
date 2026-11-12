# What the cross-host intents share (ADR 0008, 0011): random tokens that travel, digests that are
# stored, and a short life. Each model decides how its tokens are bound and spent.
module OneUseIntent
  extend ActiveSupport::Concern

  TOKEN_FORMAT = /\A[0-9a-f]{64}\z/

  included do
    scope :live, -> { where.not(expires_at: ..Time.current) }
  end

  class_methods do
    def purge_expired
      where(expires_at: ..Time.current).delete_all
    end

    private

    def new_token
      SecureRandom.hex(32)
    end

    def valid_token?(token)
      token.is_a?(String) && TOKEN_FORMAT.match?(token)
    end

    def digest(token)
      Digest::SHA256.hexdigest(token)
    end
  end
end
