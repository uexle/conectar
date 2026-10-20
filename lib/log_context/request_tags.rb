# Tags de log de um pedido, do host: a superfície e, quando há, o tenant. Só ids/slugs, nunca
# e-mail, nome, token nem cookie. O ator só se conhece depois da autenticação (ver Formatter).
module LogContext::RequestTags
  # `/api` é a superfície da API do tenant.
  def self.for(request)
    [ surface(request), tenant(request) ].compact
  end

  def self.surface(request)
    name = if request.path.start_with?("/api")
      "api"
    else
      kind = Tenancy::Host.kind(request.host)
      kind == :apex ? "portal" : kind.to_s
    end
    "surface=#{name}"
  end

  def self.tenant(request)
    slug = Tenancy::Host.tenant_slug(request.host)
    "tenant=#{slug}" if slug
  end
end
