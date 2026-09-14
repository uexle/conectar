module Localizable
  extend ActiveSupport::Concern

  included do
    around_action :switch_locale
  end

  private
  def switch_locale(&action)
    I18n.with_locale(requested_locale, &action)
  end

  # Future: current_user.locale first, then the browser, then the default.
  def requested_locale
    locales = I18n.available_locales.index_by { |locale| locale.to_s.downcase }
    locales[(accepted_languages & locales.keys).first] || I18n.default_locale
  end

  def accepted_languages
    request.env["HTTP_ACCEPT_LANGUAGE"].to_s.split(",").map { |part|
      part.split(";").first.strip.downcase
    }
  end
end
