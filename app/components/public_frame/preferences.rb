class PublicFrame
  # The theme and language buttons of the public frame: real forms to PATCH /preferences, so they
  # work without JS. With JS, Turbo sends them as a replace visit back to the same page, which the
  # public layout morphs with the scroll kept (public_preferences_controller.js); a send that fails puts the theme back with a toast. Theme: a sun in light, a moon in dark, each sending the other theme; both are
  # in the page and the theme's CSS (`.theme-light-only` / `.theme-dark-only`) shows the one on
  # screen, also when the appearance is the system's. Language: a globe with the current code,
  # sending the other locale. 32 × 32, radius 6, hairline; a 44 px touch target below sm.
  class Preferences < ViewComponent::Base
    BUTTON = "inline-flex h-8 cursor-pointer items-center justify-center gap-1.5 rounded-ui-md border border-ui-border bg-transparent " \
             "text-ui-text-2 transition-colors duration-[120ms] ease-ui hover:bg-ui-muted hover:text-ui-text " \
             "max-sm:relative max-sm:after:absolute max-sm:after:-inset-1.5 #{Ui::Base::FOCUS_RING}".freeze
    FORM = { turbo_action: "replace",
             action: "submit->public-preferences#submit turbo:submit-end->public-preferences#sent" }.freeze
    THEMES = { "light" => { icon: "sun", other: "dark" }, "dark" => { icon: "moon", other: "light" } }.freeze
    LOCALES = { "pt-BR" => { code: "PT", other: "en" }, "en" => { code: "EN", other: "pt-BR" } }.freeze

    # id: the prefix of the tooltips' ids (the footer and the menu sheet both have the buttons).
    def initialize(id:, locale: I18n.locale.to_s)
      @id = id
      @locale = LOCALES.key?(locale) ? locale : "en"
    end

    private

    def language = LOCALES.fetch(@locale)
  end
end
