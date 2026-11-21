require "test_helper"

class AuthCardTest < ViewComponent::TestCase
  include ComponentTestHelper

  test "renders the lockup, a section named by its one title, the lede and the body" do
    render_inline(AuthCard.new(title: "Log in", lede: "Use your account.", home_path: "/login")) { "The form" }

    assert_selector ".auth-panel a[href='/login'] img.theme-light-only[src='/brand/full-logo-dark-monotone.svg'][alt=conectar]"
    assert_selector ".auth-panel a[href='/login'] img.theme-dark-only[src='/brand/full-logo-dark.svg'][alt=conectar]"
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

  test "the tenant title identifies the environment and the window is decorative" do
    render_inline(AuthCard.new(title: "Log in to Acme", home_path: "/login", environment: { name: "Acme", host: "acme.conectar.localhost" })) { "x" }

    assert_selector "section h1", text: "Log in to Acme"
    assert_no_text "acme.conectar.localhost"
    assert_selector "[data-auth-window=activity][aria-hidden=true]" do
      assert_selector ".auth-window", count: 3
      assert_selector ".auth-window:first-child[data-auth-shape=activity]"
    end
    assert_no_selector ".auth-site-link"
  end

  test "the admin window is decorative and the portal link is absent" do
    render_inline(AuthCard.new(title: "Log in to the control panel", home_path: "/login", admin: true)) { "x" }

    assert_selector "[data-auth-window=provisioning][aria-hidden=true]" do
      assert_selector ".auth-window", count: 3
      assert_selector ".auth-window:first-child[data-auth-shape=progress]"
    end
    assert_no_selector ".auth-site-link"
  end

  test "the portal switches from the orders window to the API for sign up" do
    render_inline(AuthCard.new(title: "Log in", home_path: "/login"))
    assert_selector "[data-auth-window=orders][aria-hidden=true]" do
      assert_selector ".auth-window", count: 3
      assert_selector ".auth-window:first-child[data-auth-shape=grid]"
    end
    assert_selector ".auth-site-link a", text: "Back to site"

    render_inline(AuthCard.new(title: "Create account", home_path: "/login", flow: :signup, step: 1))
    assert_selector "[data-auth-window=api][aria-hidden=true]" do
      assert_selector ".auth-window", count: 3
      assert_selector ".auth-window:first-child[data-auth-shape=code]"
    end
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
