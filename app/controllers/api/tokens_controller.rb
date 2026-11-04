class Api::TokensController < Api::BaseController
  allow_unauthenticated_access
  limit_rate :api_tokens, only: :create, with: :render_rate_limited

  def create
    return reject_token(:jwt_disabled) unless access_settings.jwt_enabled

    email, password = params.expect(:email, :password)
    user = Organizations::User.authenticate_by(email:, password:)
    return reject_token(:credentials, email:, user: user || Organizations::User.find_by(email:)) unless user
    return reject_token(:forbidden, email:, user:) unless user.allow?(:api, :read, project: "*")

    audit_authentication("token.issued", auditable: user, actor: user)
    render_data({
      token: Access::Token.issue(user),
      token_type: "Bearer",
      expires_in: Access::Token::TTL.to_i
    })
  end

  private
  def reject_token(reason, email: nil, user: nil)
    audit_failed_attempt("token.failed", email:, user:, metadata: { kind: :jwt, reason: })
    render_unauthorized
  end
end
