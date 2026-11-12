# The tenant's side of a signed handoff (ADR 0008, 0011): a verifier that stays in this browser
# while the apex works, and the one-time consumption of the proof that comes back.
module Authentication::HandoffProof
  extend ActiveSupport::Concern

  include Authentication::HandoffResponse

  private
  def remember_handoff_verifier(cookie, verifier)
    cookies.signed[cookie] = {
      value: verifier, httponly: true, same_site: :lax, secure: Rails.env.production?,
      expires: Authentication::Handoff::VERIFIER_TTL.from_now
    }
  end

  def forget_handoff_verifier(cookie)
    cookies.delete(cookie, secure: Rails.env.production?)
  end

  # `[claims, nil]` or `[nil, reason]`. The verifier goes in every case, and every proof takes the
  # same claim statement, so a valid proof is spent whatever happens next.
  def consume_handoff_proof(cookie, origin:)
    verifier = cookies.signed[cookie]
    forget_handoff_verifier(cookie)

    claims, reason = Authentication::Handoff.verify(params[:token], slug: Tenancy::Record.current_tenant, verifier:, origin:)
    claimed = Organizations::HandoffConsumption.claim(claims&.fetch("jti"),
      expires_at: claims && Time.at(claims.fetch("expires_at")))
    return [ nil, reason ] if reason
    return [ nil, :replayed ] unless claimed
    return [ nil, :expired ] if Authentication::Handoff.expired?(claims)

    [ claims, nil ]
  end
end
