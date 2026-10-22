require "test_helper"

# The --ui-* tokens in the CSS are the ones docs/reference/style.md § Cor declares, light and dark.
class UiTokensTest < ActiveSupport::TestCase
  HEX = /#\h{6}/

  test "css tokens match the style.md color table" do
    css = tokens_in_css

    assert_equal doc_tokens.keys.sort, css.keys.sort
    doc_tokens.each do |name, colors|
      assert_equal colors, css.fetch(name), "--ui-#{name}"
    end
  end

  test "accent-soft keeps the alpha of the doc" do
    assert_equal [ "10%", "16%" ], doc_table.match(/^\| `accent-soft` .*?a (\d+%).*?a (\d+%)/)[1..], "style.md"
    assert_equal [ "10%", "16%" ], css_source.match(/--ui-accent-soft: light-dark\(.*? (\d+%), transparent\), .*? (\d+%), transparent\)/)[1..], "css"
  end

  private
    def doc_table
      Rails.root.join("docs/reference/style.md").read[/^## Cor\n(.*?)^## /m, 1]
    end

    def css_source
      Rails.root.join("app/assets/tailwind/ui-tokens.css").read
    end

    # `| `bg` | `#FBFAF7` | `#121311` | … |`; accent-soft reads "`#5030DE` a 10%".
    def doc_tokens
      doc_table.scan(/^\| `([a-z0-9-]+)` \| `(#\h{6})`[^|]*\| `(#\h{6})`[^|]*\|/).to_h { |name, light, dark| [ name, [ light.upcase, dark.upcase ] ] }
    end

    def tokens_in_css
      css_source.scan(/^\s*--ui-([a-z0-9-]+): light-dark\((.*)\);$/).to_h { |name, value| [ name, value.scan(HEX).map(&:upcase) ] }.select { |_, colors| colors.size == 2 }
    end
end
