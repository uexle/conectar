require "test_helper"

class LocaleTest < ActionDispatch::IntegrationTest
  test "serves pt-BR when the browser asks for it" do
    get root_url, headers: { "Accept-Language" => "pt-BR,pt;q=0.9,en;q=0.8" }

    assert_select "html[lang=?]", "pt-BR"
  end

  test "falls back to en for a language we do not have" do
    get root_url, headers: { "Accept-Language" => "fr-FR,fr;q=0.9" }

    assert_select "html[lang=?]", "en"
  end

  test "falls back to en without the header" do
    get root_url

    assert_select "html[lang=?]", "en"
  end

  test "uses the signed-in account locale before the browser language" do
    platform_user = platform_users(:one)
    platform_user.update!(locale: "pt-BR")
    sign_in_as platform_user

    get dashboard_url, headers: { "Accept-Language" => "en" }

    assert_select "html[lang=?]", "pt-BR"
    assert_select "h1", text: "Organização"
    assert_select "p", text: "Você ainda não tem um ambiente."
  end

  test "uses the browser language when the account has no locale" do
    sign_in_as platform_users(:one)

    get dashboard_url, headers: { "Accept-Language" => "pt-BR,pt;q=0.9,en;q=0.8" }

    assert_select "html[lang=?]", "pt-BR"
    assert_nil platform_users(:one).reload.locale
  end
end
