require "test_helper"

class AuthCardTest < ViewComponent::TestCase
  include ComponentTestHelper

  test "renders the lockup, a section named by its one title, the lede and the body" do
    render_inline(AuthCard.new(title: "Log in", lede: "Use your account.", home_path: "/login")) { "The form" }

    assert_selector "a[href='/login'] img.theme-light-only[src='/brand/full-logo-light.svg'][alt=conectar]"
    assert_selector "a[href='/login'] img.theme-dark-only[src='/brand/full-logo-dark.svg'][alt=conectar]"
    assert_no_selector "a[href='/login'] picture"
    assert_selector "section[aria-labelledby=auth-card-title] h1#auth-card-title", text: "Log in"
    assert_selector "h1", count: 1
    assert_selector "header p", text: "Use your account."
    assert_text "The form"
    assert_no_selector "[role=separator]"
  end

  test "alternatives come under the or divider, and the footer last" do
    render_inline(AuthCard.new(title: "Log in", home_path: "/")) do |card|
      card.with_alternatives { "Google" }
      card.with_footer { "No account yet?" }
      "The form"
    end

    assert_selector "[role=separator]", text: "or"
    assert_text "Google"
    assert_selector "div.text-center", text: "No account yet?"
  end

  test "the environment header shows its initials, its name and its host in mono" do
    render_inline(AuthCard.new(title: "Log in to Acme", home_path: "/login", environment: { name: "Acme", host: "acme.conectar.localhost" })) { "x" }

    assert_selector "header span[aria-hidden=true]", text: "A"
    assert_selector "header h1", text: "Log in to Acme"
    assert_selector "header p.font-ui-mono", text: "acme.conectar.localhost"
    assert_no_selector "header svg"
  end

  test "the admin header shows the shield and Administration" do
    render_inline(AuthCard.new(title: "Log in", home_path: "/login", admin: true)) { "x" }

    assert_selector "header p", text: "Administration" do
      assert_selector "svg[aria-hidden=true]"
    end
    assert_no_selector "header .font-ui-mono"
  end

  test "the admin kicker follows the locale" do
    I18n.with_locale(:"pt-BR") { render_inline(AuthCard.new(title: "Entrar", home_path: "/", admin: true)) { "x" } }

    assert_selector "header p", text: "Administração"
  end

  test "refuses a missing title, both headers, or an incomplete environment" do
    assert_raises(ArgumentError) { AuthCard.new(title: "", home_path: "/") }
    assert_raises(ArgumentError) { AuthCard.new(title: "x", home_path: "/", admin: true, environment: { name: "Acme", host: "a" }) }
    assert_raises(ArgumentError) { AuthCard.new(title: "x", home_path: "/", environment: { name: "Acme" }) }
  end

  test "refuses class and style from outside" do
    assert_raises(ArgumentError) { AuthCard.new(title: "x", home_path: "/", class: "y") }
    assert_raises(ArgumentError) { AuthCard.new(title: "x", home_path: "/", style: "y") }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios AuthCardPreview
  end
end
