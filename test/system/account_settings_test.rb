require "application_system_test_case"

class AccountSettingsTest < ApplicationSystemTestCase
  test "account forms update in place with toasts" do
    visit signup_path
    fill_in "First name", with: "Ada"
    fill_in "Last name", with: "Lovelace"
    fill_in "Email", with: "ada-#{SecureRandom.hex(4)}@example.com"
    fill_in "Password", with: "password"
    fill_in "Confirm password", with: "password"
    click_on "Create account"
    assert_current_path dashboard_path

    visit account_path
    assert_current_path account_path
    assert_no_selector "h1"

    fill_in "Email", with: platform_users(:two).email
    click_on "Update email"
    assert_current_path account_path
    assert_selector "[data-flash=alert]", text: /already been taken/

    fill_in "Email", with: "ada-updated-#{SecureRandom.hex(4)}@example.com"
    click_on "Update email"
    assert_current_path account_path
    assert_selector "[data-flash=notice]", text: "Account updated."

    select "Português", from: "Language"
    assert_current_path account_path
    assert_selector "[data-flash=notice]", text: "Conta atualizada."
    assert_selector "html[lang=pt-BR]"
    assert_link "Conta"

    select "Escura", from: "Aparência"
    assert_current_path account_path
    assert_selector "[data-flash=notice]", text: "Conta atualizada."
    assert_selector "html[data-theme=conectar-dark]"

    fill_in "Nova senha", with: "new-password"
    fill_in "Confirmar senha", with: "new-password"
    fill_in "Senha atual", with: "password"
    click_on "Atualizar senha"
    assert_current_path account_path
    assert_selector "[data-flash=notice]", text: "Conta atualizada."
  end

  test "logout and login apply the server theme without a full reload" do
    email = "ada-theme-#{SecureRandom.hex(4)}@example.com"

    visit signup_path
    fill_in "First name", with: "Ada"
    fill_in "Last name", with: "Lovelace"
    fill_in "Email", with: email
    fill_in "Password", with: "password"
    fill_in "Confirm password", with: "password"
    click_on "Create account"
    assert_current_path dashboard_path

    visit account_path
    assert_current_path account_path
    select "Light", from: "Appearance"
    assert_selector "html[data-theme=conectar]"

    within "aside" do
      click_button "Log out"
    end
    assert_current_path login_path
    assert_selector "html:not([data-theme])"

    fill_in "Email", with: email
    fill_in "Password", with: "password"
    click_on "Log in"
    assert_selector "html[data-theme=conectar]"
  end
end
