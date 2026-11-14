# Todos os limites de taxa da plataforma: o teto e a janela de cada um (LIMITS) e as formas de aplicar.
# `limit_rate` é o `rate_limit` do Rails com o teto do catálogo; os contadores em duas etapas servem a
# quem checa antes e conta só um resultado (falha de credencial na API) ou por outra chave que não o IP
# (código por e-mail). Tudo lê `Rails.cache` na hora do pedido: o namespace do tenant vem dele e os
# testes trocam o store. Tetos documentados em docs/product/behavior.md (API, arquivo, código por
# e-mail) e na ADR 0001.
module RateLimits
  extend ActiveSupport::Concern

  WINDOW = 3.minutes

  LIMITS = {
    sign_in: { to: 10 },
    sign_up: { to: 10 },
    password_reset: { to: 10 },
    reauthentication: { to: 10 },
    identity: { to: 10 },
    google_sign_in_start: { to: 10 },
    google_sign_in_consume: { to: 10 },
    google_sign_up_start: { to: 10 },
    google_sign_up_consume: { to: 10 },
    google_connect_start: { to: 10 },
    google_connect_consume: { to: 10 },
    handoff_start: { to: 10 },
    handoff_issue: { to: 10 },
    handoff_consume: { to: 10 },
    email_code_request: { to: 10 },
    email_code_verify: { to: 20 },
    reauthentication_code_request: { to: 10 },
    email_code_cooldown: { to: 1, within: 60.seconds },
    email_code_hourly: { to: 5, within: 1.hour },
    direct_uploads: { to: 30 },
    api_tokens: { to: 10 },
    api_basic_fail: { to: 10 },
    api_basic_ok: { to: 120 },
    api_jwt_invalid: { to: 30 },
    api_jwt_valid: { to: 300 },
    api_json_file: { to: 30 }
  }.transform_values { |limit| { within: WINDOW, **limit }.freeze }.freeze

  class_methods do
    # Conta cada pedido (por IP, salvo `by:`) e responde com `with:` acima do teto; por controller.
    def limit_rate(name, with:, by: -> { request.remote_ip }, **options)
      limit = LIMITS.fetch(name)
      before_action(**options) do
        rate_limiting(**limit, by:, with:, store: Rails.cache, name:, scope: controller_path)
      end
    end
  end

  private
  # O teto já foi atingido? Não conta este pedido.
  def rate_limit_reached?(name, by:)
    Rails.cache.read(rate_limit_key(name, by)).to_i >= LIMITS.fetch(name)[:to]
  end

  # Conta um pedido e diz se passou do teto. A janela começa no primeiro e não se estende.
  def hit_rate_limit!(name, by:)
    limit = LIMITS.fetch(name)
    Rails.cache.increment(rate_limit_key(name, by), 1, expires_in: limit[:within]).to_i > limit[:to]
  end

  def rate_limit_key(name, by)
    [ "rate-limit", name, by ].join(":")
  end
end
