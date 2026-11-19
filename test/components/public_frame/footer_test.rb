require "test_helper"

class PublicFrame::FooterTest < ViewComponent::TestCase
  test "the graphite band with the monotone lockup, the line, the three columns and the signature" do
    render_inline(PublicFrame::Footer.new(signed_in: false))

    assert_selector "footer.bg-ui-graphite > div.\\[color-scheme\\:dark\\]"
    assert_selector "footer a[href='/'] img[src='/brand/full-logo-dark-monotone.svg'][alt=conectar]"
    assert_selector "footer p", text: "Your operation's data, in order."
    columns = page.all("footer h2").map { |heading| [ heading.text, heading.sibling("ul").all("a").map { |link| [ link.text, link[:href] ] } ] }
    assert_equal [
      [ "Product", [ [ "Journey", "/#how-it-works" ], [ "API", "/#documentation" ], [ "Pricing", "/#pricing" ] ] ],
      [ "Docs", [ [ "API guide", "/docs" ], [ "Authentication", "/docs/authentication" ], [ "Errors", "/docs/errors" ] ] ],
      [ "Account", [ [ "Log in", "/login" ], [ "Create account", "/signup" ] ] ]
    ], columns
    assert_selector "footer .border-t p", text: "— conectar · #{Time.current.year}"
    assert_selector "footer .border-t form[action='/preferences']", count: 2
  end

  test "signed in, the Account column leads to the dashboard" do
    render_inline(PublicFrame::Footer.new(signed_in: true))

    assert_equal [ [ "Dashboard", "/dashboard" ] ], page.find("footer h2", text: "Account").sibling("ul").all("a").map { |link| [ link.text, link[:href] ] }
  end

  test "in pt-BR" do
    I18n.with_locale(:"pt-BR") { render_inline(PublicFrame::Footer.new(signed_in: false)) }

    assert_selector "footer p", text: "Os dados da operação, em ordem."
    assert_equal %w[Produto Docs Conta], page.all("footer h2").map(&:text)
    assert_link "Guia da API"
    assert_link "Criar conta"
  end

  test "previews render" do
    %w[visitor signed_in].each { |scenario| render_preview(scenario, from: PublicFrame::FooterPreview) }

    assert_selector "footer"
  end
end
