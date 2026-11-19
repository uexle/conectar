require "test_helper"

class PreferencesControllerTest < ActionDispatch::IntegrationTest
  test "a visitor's choice goes to host-only cookies of the apex, with no session, and back to the page with 303" do
    assert_no_difference -> { Platform::Session.count } do
      patch preferences_url, params: { appearance: "dark" }, headers: { "Referer" => "http://conectar.localhost/docs/errors" }
    end

    assert_response :see_other
    assert_redirected_to "http://conectar.localhost/docs/errors"
    assert_equal "dark", cookies[:appearance]
    set_cookie = Array(response.headers["Set-Cookie"]).join("\n")
    assert_match(/\Aappearance=dark;/i, set_cookie)
    assert_no_match(/domain=/i, set_cookie)
    assert_match(/httponly/i, set_cookie)
    assert_match(/samesite=lax/i, set_cookie)

    patch preferences_url, params: { locale: "pt-BR" }, headers: { "Referer" => "http://conectar.localhost/signup" }
    assert_redirected_to "http://conectar.localhost/signup"
    assert_equal "pt-BR", cookies[:locale]
  end

  test "signed in on the apex, the choice goes to the account and no cookie is written" do
    user = platform_users(:one)
    sign_in_as user

    patch preferences_url, params: { appearance: "dark" }, headers: { "Referer" => "http://conectar.localhost/docs" }
    assert_redirected_to "http://conectar.localhost/docs"
    patch preferences_url, params: { locale: "pt-BR" }, headers: { "Referer" => "http://conectar.localhost/docs" }

    assert_equal [ "dark", "pt-BR" ], user.reload.values_at(:appearance, :locale)
    assert_nil cookies[:appearance]
    assert_nil cookies[:locale]
    assert_no_match(/appearance=|locale=/, Array(response.headers["Set-Cookie"]).join("\n"))

    get account_url
    assert_select "input[name='platform_user[appearance]'][value=dark][checked]"
    assert_select "input[name='platform_user[locale]'][value=pt-BR][checked]"
  end

  test "signed in, the choice saves even when another attribute of the account is invalid" do
    user = platform_users(:one)
    sign_in_as user
    user.update_column(:first_name, "")
    assert_not user.reload.valid?

    patch preferences_url, params: { appearance: "dark" }, headers: { "Referer" => "http://conectar.localhost/docs" }
    assert_response :see_other
    patch preferences_url, params: { locale: "pt-BR" }, headers: { "Referer" => "http://conectar.localhost/docs" }
    assert_response :see_other

    assert_equal [ "dark", "pt-BR", "" ], user.reload.values_at(:appearance, :locale, :first_name)
    assert_nil cookies[:appearance]
  end

  test "a value off the list, an unknown field or nothing is 422 and saves nothing" do
    [ { appearance: "system" }, { appearance: "blue" }, { locale: "fr" }, { locale: "pt-br" }, { appearance: "dark", locale: "xx" }, { grid_density: "compact" }, {} ].each do |params|
      patch preferences_url, params: params

      assert_response :unprocessable_content, params.inspect
      assert_nil cookies[:appearance], params.inspect
      assert_nil cookies[:locale], params.inspect
    end

    user = platform_users(:one)
    sign_in_as user
    assert_no_changes -> { user.reload.attributes.slice("appearance", "locale") } do
      patch preferences_url, params: { appearance: "system" }
    end
    assert_response :unprocessable_content
  end

  test "goes back only to a page of the same host, else to the root" do
    patch preferences_url, params: { locale: "en" }, headers: { "Referer" => "https://evil.example/phish" }
    assert_redirected_to "http://conectar.localhost/"

    patch preferences_url, params: { locale: "en" }, headers: { "Referer" => "http://admin.conectar.localhost/organizations" }
    assert_redirected_to "http://conectar.localhost/"

    patch preferences_url, params: { locale: "en" }
    assert_redirected_to "http://conectar.localhost/"
  end

  test "exists only on the apex" do
    %w[admin.conectar.localhost acme.conectar.localhost].each do |host|
      patch "http://#{host}/preferences", params: { appearance: "dark" }

      assert_response :not_found, host
      assert_nil cookies[:appearance], host
    end
  end

  test "needs the CSRF token, which the guide's forms carry" do
    ActionController::Base.allow_forgery_protection = true

    patch preferences_url, params: { appearance: "dark" }
    assert_response :unprocessable_content
    assert_nil cookies[:appearance]

    get docs_url
    token = css_select("footer form[action='/preferences'] input[name=authenticity_token]").first["value"]
    patch preferences_url, params: { appearance: "dark", authenticity_token: token }
    assert_response :see_other
    assert_equal "dark", cookies[:appearance]
  ensure
    ActionController::Base.allow_forgery_protection = false
  end

  test "precedence: the account, then the cookie, then Accept-Language or the system, then the default" do
    get docs_url, headers: { "Accept-Language" => "pt-BR" }
    assert_select "html[lang=pt-BR]:not([data-theme])"

    patch preferences_url, params: { locale: "pt-BR" }
    patch preferences_url, params: { appearance: "dark" }
    get docs_url, headers: { "Accept-Language" => "en" }
    assert_select "html[lang=pt-BR][data-theme=conectar-dark]"
    assert_select "footer p", text: "Os dados da operação, em ordem."

    patch preferences_url, params: { locale: "en" }
    patch preferences_url, params: { appearance: "light" }
    get login_url, headers: { "Accept-Language" => "pt-BR" }
    assert_select "html[lang=en][data-theme=conectar]"

    user = platform_users(:one)
    user.update!(locale: "pt-BR", appearance: "system")
    sign_in_as user
    get docs_url, headers: { "Accept-Language" => "en" }
    assert_select "html[lang=pt-BR]:not([data-theme])"
  end

  test "the cookie holds on every page of the apex and means nothing off it" do
    sent = { "Cookie" => "locale=pt-BR; appearance=dark", "Accept-Language" => "en" }

    %w[/ /login /signup /docs].each do |path|
      get "http://conectar.localhost#{path}", headers: sent
      assert_select "html[lang=pt-BR][data-theme=conectar-dark]", 1, path
    end

    get "http://admin.conectar.localhost/login", headers: sent
    assert_select "html[lang=en]:not([data-theme])"
  end
end
