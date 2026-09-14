require "test_helper"

class LocaleTest < ActionDispatch::IntegrationTest
  test "serves pt-BR when the browser asks for it" do
    get root_url, headers: { "Accept-Language" => "pt-BR,pt;q=0.9,en;q=0.8" }

    assert_select "html[lang=?]", "pt-BR"
  end

  test "serves pt-BR for a plain pt" do
    get root_url, headers: { "Accept-Language" => "pt" }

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
end
