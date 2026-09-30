module Authenticatable
  extend ActiveSupport::Concern

  included do
    has_secure_password
    generates_token_for :password_reset, expires_in: 15.minutes
    normalizes :email, with: ->(e) { e.strip.downcase }
  end
end
