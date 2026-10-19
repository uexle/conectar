# Contexto das linhas de log: onde (superfície, tenant), quem (ator) e em que job.
# Só ids — nunca e-mail, nome, token nem cookie. Log de aplicação é para operar; o
# histórico de ações de usuários é a auditoria, que tem tabela própria.
module LogContext
  module_function

  # Host do pedido; `/api` é a superfície da API do tenant.
  def surface_tag(request)
    surface = if request.path.start_with?("/api")
      "api"
    else
      kind = Tenancy::Host.kind(request.host)
      kind == :apex ? "portal" : kind.to_s
    end
    "surface=#{surface}"
  end

  def tenant_tag(request)
    slug = Tenancy::Host.tenant_slug(request.host)
    "tenant=#{slug}" if slug
  end

  # Ator da sessão ou do token da API, por id. Lê só a chave da sessão: carregar a
  # associação aqui logaria SQL e voltaria a este método. Sem sessão, nada.
  def actor
    api_user = Current.api_user
    return "organizations_user:#{api_user.id}" if api_user

    session = Current.session
    %w[ organizations_user platform_user ].each do |kind|
      id = session.try(:"#{kind}_id")
      return "#{kind}:#{id}" if id
    end
    nil
  end

  def filter(hash)
    ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters).filter(hash)
  end

  def install(logger)
    return unless logger.respond_to?(:formatter) && logger.formatter

    logger.formatter.extend(Formatter) unless logger.formatter.is_a?(Formatter)
  end
end
