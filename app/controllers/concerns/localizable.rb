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
    accepted_languages.filter_map { |tag| supported_locale(tag) }.first || I18n.default_locale
  end

  # "pt-BR,pt;q=0.9,en;q=0.8" in browser order; q values are not weighed.
  def accepted_languages
    request.env["HTTP_ACCEPT_LANGUAGE"].to_s.scan(/[a-z]{1,8}(?:-[a-z0-9]{1,8})*/i)
  end

  # A plain "pt" takes pt-BR: the region variant is the only Portuguese here.
  def supported_locale(tag)
    normalized = tag.downcase

    I18n.available_locales.find do |locale|
      name = locale.to_s.downcase
      name == normalized || name.start_with?("#{normalized}-")
    end
  end
end
