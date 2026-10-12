module Api::Locale
  extend ActiveSupport::Concern

  included do
    around_action :switch_api_locale
  end

  private
  def switch_api_locale(&action)
    I18n.with_locale(header_or_default_locale, &action)
  end

  def header_or_default_locale
    locales = available_locales
    locales[(accepted_languages & locales.keys).first] || I18n.default_locale
  end

  def apply_user_locale
    persisted = Current.api_user&.locale.to_s.downcase.presence
    mapped = available_locales[persisted]
    I18n.locale = mapped if mapped
  end

  def available_locales
    I18n.available_locales.index_by { |locale| locale.to_s.downcase }
  end

  def accepted_languages
    request.env["HTTP_ACCEPT_LANGUAGE"].to_s.split(",").map { |part|
      part.split(";").first.strip.downcase
    }
  end
end
