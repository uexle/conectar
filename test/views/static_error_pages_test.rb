require "test_helper"

# The static pages in public/ have no Rails and no importmap: they are checked as files.
class StaticErrorPagesTest < ActiveSupport::TestCase
  TITLES = {
    "400.html" => [ "This request couldn’t be read" ],
    "404.html" => [ "This page isn’t here", "Esta página não está aqui" ],
    "406-unsupported-browser.html" => [ "This browser isn’t supported" ],
    "422.html" => [ "This change couldn’t be saved" ],
    "500.html" => [ "Something went wrong", "Algo deu errado" ]
  }.freeze

  TITLES.each do |file, titles|
    test "#{file} uses the shared stylesheet, Geist and the lockup" do
      html = Rails.root.join("public", file).read

      assert_includes html, %(<link rel="stylesheet" href="/error.css">)
      assert_match %r{fonts\.googleapis\.com/css2\?family=Geist:wght@400;500;600&family=Geist\+Mono:wght@400;500}, html
      assert_no_match(/Outfit/, html)
      assert_includes html, %(<source srcset="/brand/full-logo-dark.svg" media="(prefers-color-scheme: dark)">)
      assert_match %r{<img class="logo" src="/brand/full-logo-light\.svg" alt="conectar" width="77" height="22">}, html
      assert_includes html, %(<meta name="theme-color" content="#FBFAF7" media="(prefers-color-scheme: light)">)
      assert_includes html, %(<meta name="theme-color" content="#121311" media="(prefers-color-scheme: dark)">)
      titles.each { |title| assert_includes html, title }
    end
  end

  test "error.css only uses colors from the style.md table" do
    table = Rails.root.join("docs/reference/style.md").read[/^## Cor\n(.*?)^## /m, 1]
    allowed = table.scan(/^\| `[a-z0-9-]+` \| `(#\h{6})`[^|]*\| `(#\h{6})`/).flatten.map(&:upcase)
    used = Rails.root.join("public/error.css").read.scan(/#\h{3,8}\b/).map(&:upcase).uniq

    assert_empty used - allowed
    assert_not_empty used
  end
end
