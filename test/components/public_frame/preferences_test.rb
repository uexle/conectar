require "test_helper"

class PublicFrame::PreferencesTest < ViewComponent::TestCase
  test "the theme: a sun that sends dark, shown in light, and a moon that sends light, shown in dark, in one real form" do
    render_inline(PublicFrame::Preferences.new(id: "prefs", locale: "en"))

    form = page.find("form[action='/preferences'][method=post][data-turbo-action=replace]", match: :first)
    assert_no_selector "form[data-turbo=false]"
    assert_selector "[data-controller=public-preferences] form[data-turbo-action=replace]", count: 2
    assert_selector "template[data-public-preferences-target=failed]", visible: :all
    assert form.has_selector?("input[name=_method][value=patch]", visible: :all)
    form.assert_selector ".theme-light-only button[type=submit][name=appearance][value=dark][aria-label='Switch to the dark theme'] svg"
    form.assert_selector ".theme-dark-only button[type=submit][name=appearance][value=light][aria-label='Switch to the light theme'] svg"
    form.assert_selector "button.w-8.h-8.rounded-ui-md.border.border-ui-border.text-ui-text-2", count: 2
    form.assert_selector "#prefs-light-tip[role=tooltip]", text: "Switch to the dark theme", visible: :all
    form.assert_selector "#prefs-dark-tip[role=tooltip]", text: "Switch to the light theme", visible: :all
  end

  test "the language: a globe with the current code that sends the other locale, and the tooltip" do
    render_inline(PublicFrame::Preferences.new(id: "prefs", locale: "en"))

    assert_selector "button[type=submit][name=locale][value=pt-BR][aria-label='Switch the language to Português']", text: "EN"
    assert_selector "button[name=locale] span.font-ui-mono.text-ui-kicker", text: "EN"
    assert_selector "#prefs-locale-tip[role=tooltip]", text: "Português · English", visible: :all

    I18n.with_locale(:"pt-BR") { render_inline(PublicFrame::Preferences.new(id: "prefs", locale: "pt-BR")) }
    assert_selector "button[name=locale][value=en][aria-label='Mudar o idioma para English']", text: "PT"
    assert_selector "button[name=appearance][value=dark][aria-label='Mudar para o tema escuro']"
  end

  test "below sm, a 44 px touch target around the 32 px buttons" do
    render_inline(PublicFrame::Preferences.new(id: "prefs"))

    assert_selector "button.max-sm\\:after\\:-inset-1\\.5.max-sm\\:relative", count: 3
  end

  test "previews render" do
    %w[english portuguese].each { |scenario| render_preview(scenario, from: PublicFrame::PreferencesPreview) }

    assert_selector "button[name=locale]"
  end
end
