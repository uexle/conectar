require "test_helper"

class AccountsControllerTest < ActionDispatch::IntegrationTest
  setup { @platform_user = platform_users(:one) }

  test "requires authentication" do
    get account_url

    assert_redirected_to login_url
  end

  test "shows the account form when signed in" do
    sign_in_as @platform_user
    get account_url

    assert_response :success
    assert_select "title", text: "Account · conectar"
    assert_select "h1", false
    assert_select "#toasts.toast.toast-top.toast-center"
    assert_select ".card.card-border.bg-base-200", count: 5
    assert_select "form[action=?]", account_path, count: 5
    assert_select "form[data-turbo=false]", false
    assert_select "input[name=?][value=?]", "platform_user[first_name]", "One"
    assert_select "input[name=?][value=?]", "platform_user[last_name]", "User"
    assert_select "button[type=submit][data-form-loading-target=button]", text: /Update name/
    assert_select "input[name=?][value=?]", "platform_user[email]", "one@example.com"
    assert_select ".join input[name=?]", "platform_user[email]"
    assert_select ".join button[type=submit]", text: /Update email/
    assert_select "input[name=?][type=password]", "platform_user[password]"
    assert_select "input[name=?][type=password]", "platform_user[password_confirmation]"
    assert_select ".join input[name=?][type=password]", "platform_user[password_challenge]"
    assert_select ".join button[type=submit]", text: /Update password/
    assert_select "select[name=?]", "platform_user[locale]"
    assert_select "option[value=?]", "en"
    assert_select "option[value=?]", "pt-BR"
    assert_select "select[name=?]", "platform_user[appearance]"
    assert_select "option[value=?][selected]", "system"
    assert_select "html[data-theme]", false
    assert_select "form[data-controller=auto-submit]", count: 1
    assert_select "form[data-controller=form-loading]", count: 3
    assert_select "select[data-controller=appearance]"
    assert_select "a[href=?]", account_path, text: /Account/
    assert_select "aside a[href=?][aria-current=page]", account_path, text: /Account/
    assert_select "aside a[href=?][aria-current=page]", dashboard_path, false
    assert_select "form[action=?] button[aria-label=?]", logout_path, "Log out"
    assert_select "#account-settings.max-w-4xl"
    assert_select ".max-w-4xl .breadcrumbs", false
    assert_select ".max-w-\\[90rem\\] .breadcrumbs", false
    assert_select ".breadcrumbs a[href=?]", dashboard_path
    assert_select ".breadcrumbs", text: /Account/
    assert_select ".breadcrumbs svg", count: 1
    assert_select "button.btn-outline", text: "Download", count: 0
    assert_select "a[href*=admin]", false
    assert_select "input[name*=slug]", false
  end

  test "updates the name" do
    sign_in_as @platform_user

    patch account_url, params: {
      platform_user: { first_name: "Ada", last_name: "Lovelace" }
    }

    assert_redirected_to account_url
    @platform_user.reload
    assert_equal "Ada", @platform_user.first_name
    assert_equal "Lovelace", @platform_user.last_name
    assert_equal "one@example.com", @platform_user.email
    assert @platform_user.authenticate("password")
  end

  test "updates the name in place over turbo stream" do
    sign_in_as @platform_user

    patch account_url, params: {
      platform_user: { first_name: "Ada", last_name: "Lovelace" }
    }, as: :turbo_stream

    assert_response :success
    assert_equal Mime[:turbo_stream], @response.media_type
    assert_select "turbo-stream[action=update][target=toasts]" do
      assert_select "[data-flash=notice]", text: "Account updated."
    end
    assert_select "turbo-stream[action=update][target=chrome-account-name]", text: "Ada Lovelace"
    assert_select "turbo-stream[action=update][target=chrome-account-initial]", text: "A"
    @platform_user.reload
    assert_equal "Ada", @platform_user.first_name
    assert_equal "Lovelace", @platform_user.last_name
  end

  test "updates the email" do
    sign_in_as @platform_user

    patch account_url, params: {
      platform_user: { email: "ada@example.com" }
    }

    assert_redirected_to account_url
    assert_equal "ada@example.com", @platform_user.reload.email
  end

  test "updates the email in place over turbo stream" do
    sign_in_as @platform_user

    patch account_url, params: {
      platform_user: { email: "ada@example.com" }
    }, as: :turbo_stream

    assert_response :success
    assert_select "turbo-stream[action=update][target=toasts]" do
      assert_select "[data-flash=notice]", text: "Account updated."
    end
    assert_equal "ada@example.com", @platform_user.reload.email
  end

  test "updates the locale" do
    sign_in_as @platform_user

    patch account_url, params: {
      platform_user: { locale: "pt-BR" }
    }

    assert_redirected_to account_url
    follow_redirect!
    assert_select "html[lang=?]", "pt-BR"
    assert_select "[data-flash=notice]", text: "Conta atualizada."
    assert_select "h1", false
    assert_equal "pt-BR", @platform_user.reload.locale
  end

  test "updates the locale in place over turbo stream" do
    sign_in_as @platform_user

    patch account_url, params: {
      platform_user: { locale: "pt-BR" }
    }, as: :turbo_stream

    assert_response :success
    assert_select "turbo-stream[action=set_document_lang][lang=?]", "pt-BR"
    assert_select "turbo-stream[action=update][target=toasts]" do
      assert_select "[data-flash=notice]", text: "Conta atualizada."
    end
    assert_select "turbo-stream[action=update][target=chrome-nav-items]" do
      assert_select "a[href=?]", account_path, text: /Conta/
    end
    assert_select "turbo-stream[action=replace][target=account-settings]" do
      assert_select "label", text: "Idioma"
    end
    assert_equal "pt-BR", @platform_user.reload.locale
  end

  test "updates appearance and forces the theme" do
    sign_in_as @platform_user

    patch account_url, params: {
      platform_user: { appearance: "dark" }
    }

    assert_redirected_to account_url
    follow_redirect!
    assert_equal "dark", @platform_user.reload.appearance
    assert_select "html[data-theme=?]", "conectar-dark"
    assert_select "link[rel=icon][href=?]", "/brand/logo-dark.svg"
    assert_select "aside img[src=?]", "/brand/logo-dark.svg"
    assert_select "aside img[src=?]", "/brand/logo-dark-monotone.svg", false
  end

  test "updates appearance to light and uses the monotone compact mark" do
    sign_in_as @platform_user

    patch account_url, params: {
      platform_user: { appearance: "light" }
    }

    assert_redirected_to account_url
    follow_redirect!
    assert_equal "light", @platform_user.reload.appearance
    assert_select "html[data-theme=?]", "conectar"
    assert_select "aside img[src=?]", "/brand/logo-dark-monotone.svg"
    assert_select "aside img[src=?]", "/brand/logo-dark.svg", false
    assert_select "aside a[class*='text-neutral-content']"
  end

  test "updates appearance in place over turbo stream" do
    sign_in_as @platform_user

    patch account_url, params: {
      platform_user: { appearance: "dark" }
    }, as: :turbo_stream

    assert_response :success
    assert_select "turbo-stream[action=set_document_theme][theme=?]", "conectar-dark"
    assert_select "turbo-stream[action=update][target=toasts]" do
      assert_select "[data-flash=notice]", text: "Account updated."
    end
    assert_select "turbo-stream[action=replace][target=chrome-sidebar-lockup]" do
      assert_select "a[href=?]", dashboard_path
    end
    assert_select "turbo-stream[action=replace][target=chrome-navbar-lockup]" do
      assert_select "a[href=?]", dashboard_path
    end
    assert_select "turbo-stream[action=replace][target=chrome-sidebar-mark]" do
      assert_select "img[src=?]", "/brand/logo-dark.svg"
    end
    assert_equal "dark", @platform_user.reload.appearance
  end

  test "clears the forced theme in place when appearance returns to system" do
    sign_in_as @platform_user
    @platform_user.update!(appearance: "dark")

    patch account_url, params: {
      platform_user: { appearance: "system" }
    }, as: :turbo_stream

    assert_response :success
    assert_select "turbo-stream[action=set_document_theme]:not([theme])"
    assert_equal "system", @platform_user.reload.appearance
  end

  test "updates the password when confirmation and current password are present" do
    sign_in_as @platform_user

    patch account_url, params: {
      platform_user: {
        password: "new-password",
        password_confirmation: "new-password",
        password_challenge: "password"
      }
    }

    assert_redirected_to account_url
    assert @platform_user.reload.authenticate("new-password")
  end

  test "keeps the password when another section is updated" do
    sign_in_as @platform_user
    digest = @platform_user.password_digest

    patch account_url, params: {
      platform_user: { first_name: "Ada", last_name: @platform_user.last_name }
    }

    assert_redirected_to account_url
    assert_equal digest, @platform_user.reload.password_digest
  end

  test "rejects a taken email" do
    sign_in_as @platform_user

    patch account_url, params: {
      platform_user: { email: platform_users(:two).email }
    }

    assert_response :unprocessable_entity
    assert_select "[data-flash=alert]", /already been taken/
    assert_equal "one@example.com", @platform_user.reload.email
  end

  test "rejects a taken email in place over turbo stream" do
    sign_in_as @platform_user

    patch account_url, params: {
      platform_user: { email: platform_users(:two).email }
    }, as: :turbo_stream

    assert_response :unprocessable_entity
    assert_select "turbo-stream[action=update][target=toasts]" do
      assert_select "[data-flash=alert]", /already been taken/
    end
    assert_equal "one@example.com", @platform_user.reload.email
  end

  test "rejects a new password without confirmation" do
    sign_in_as @platform_user

    patch account_url, params: {
      platform_user: {
        password: "new-password",
        password_confirmation: "",
        password_challenge: "password"
      }
    }

    assert_response :unprocessable_entity
    assert_select "[data-flash=alert]", /Password confirmation/
    assert @platform_user.reload.authenticate("password")
  end

  test "rejects a new password without the current password" do
    sign_in_as @platform_user

    patch account_url, params: {
      platform_user: {
        password: "new-password",
        password_confirmation: "new-password"
      }
    }

    assert_response :unprocessable_entity
    assert_select "[data-flash=alert]", /Current password/
    assert @platform_user.reload.authenticate("password")
  end

  test "rejects a new password when the current password is wrong" do
    sign_in_as @platform_user

    patch account_url, params: {
      platform_user: {
        password: "new-password",
        password_confirmation: "new-password",
        password_challenge: "nope"
      }
    }

    assert_response :unprocessable_entity
    assert_select "[data-flash=alert]", /Current password/
    assert @platform_user.reload.authenticate("password")
  end

  test "does not serve the account on a tenant host" do
    sign_in_as @platform_user
    get "http://acme.conectar.localhost/dashboard/account"

    assert_response :not_found
  end
end
