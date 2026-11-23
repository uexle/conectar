module Localizable
  extend ActiveSupport::Concern

  # A visitor's choice in the public frame (PATCH /preferences): a host-only cookie of the apex, read
  # only there. Precedence: the account, then the cookie, then Accept-Language (locale) or the system
  # (appearance), then the default.
  VISITOR_PREFERENCES = { appearance: %w[light dark], locale: %w[en pt-BR] }.freeze

  included do
    around_action :switch_locale
  end

  def self.visitor_preference(request, name)
    return unless Tenancy::Host.kind(request.host) == :apex

    request.cookie_jar[name].presence_in(VISITOR_PREFERENCES.fetch(name))
  end

  private
  def switch_locale(&action)
    I18n.with_locale(requested_locale, &action)
  end

  def requested_locale
    locales = I18n.available_locales.index_by { |locale| locale.to_s.downcase }
    resume_session
    user = Current.organizations_user || Current.platform_user
    persisted = user&.locale.to_s.downcase.presence
    locales[persisted] || locales[Localizable.visitor_preference(request, :locale).to_s.downcase] ||
      locales[(accepted_languages & locales.keys).first] || I18n.default_locale
  end

  def accepted_languages
    request.env["HTTP_ACCEPT_LANGUAGE"].to_s.split(",").map { |part|
      part.split(";").first.strip.downcase
    }
  end
end
