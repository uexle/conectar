# Responses of a cross-host handoff (ADR 0008, 0011) carry one-use proofs in their URLs: never cache
# them and never pass them on as a referrer.
module Authentication::HandoffResponse
  private
  def protect_handoff_response
    response.set_header("Referrer-Policy", "no-referrer")
    response.set_header("Cache-Control", "no-store")
  end
end
