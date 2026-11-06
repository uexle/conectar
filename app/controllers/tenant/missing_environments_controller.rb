# No tenant authentication or application layout for an unavailable address.
class Tenant::MissingEnvironmentsController < ActionController::Base
  layout false

  def show
    @host = request.host if Tenancy::Host.tenant_slug(request.host)
    @portal_url = root_url(host: Tenancy::Host.apex)
    language = request.env["HTTP_ACCEPT_LANGUAGE"].to_s[/\A[a-z]+/i]
    locale = language&.casecmp?("pt") ? :"pt-BR" : :en

    I18n.with_locale(locale) { render status: :not_found }
  end
end
