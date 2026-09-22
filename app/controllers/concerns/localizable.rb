module Localizable
  extend ActiveSupport::Concern

  included do
    around_action :switch_locale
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
    locales[persisted] || locales[(accepted_languages & locales.keys).first] || I18n.default_locale
  end

  def accepted_languages
    request.env["HTTP_ACCEPT_LANGUAGE"].to_s.split(",").map { |part|
      part.split(";").first.strip.downcase
    }
  end
end
