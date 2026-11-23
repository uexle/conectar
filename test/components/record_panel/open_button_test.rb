require "test_helper"

class RecordPanel::OpenButtonTest < ViewComponent::TestCase
  test "shows the localized action with a decorative icon and opens the top-level page" do
    I18n.with_locale(:"pt-BR") { render_inline(RecordPanel::OpenButton.new(href: "/records/1")) }

    assert_selector "a[data-command='Abrir página']:not([aria-keyshortcuts])"
    assert_link "Abrir", href: "/records/1", exact: true
    assert_selector "a[data-turbo-frame=_top].h-7.bg-transparent svg[aria-hidden=true]"
  end
end
