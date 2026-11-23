require "test_helper"

# Visual classes belong inside app/components/ (docs/reference/style.md).
class UiClassLintTest < ActiveSupport::TestCase
  LAYOUT_TEXT = %w[ left center right justify start end wrap nowrap balance pretty ellipsis clip ].freeze
  TYPE = %w[ italic not-italic uppercase lowercase capitalize normal-case underline no-underline line-through antialiased tabular-nums ].freeze
  DAISY = %w[
    alert avatar badge breadcrumbs btn card carousel chat checkbox collapse countdown diff divider dock
    drawer dropdown fieldset file-input filter floating-label footer hero indicator input join kbd label
    link list loading mask menu mockup modal navbar pagination progress radio range rating select skeleton
    stack stat status steps swap tab table tabs textarea timeline toast toggle tooltip validator
  ].freeze
  PREFIXED = /\A(?:bg|border|divide|outline|ring|shadow|rounded|font|tracking|leading|decoration|fill|stroke|opacity|accent|caret|placeholder|from|via|to|backdrop)(?:-|\z)/
  DAISY_CLASS = /\A(?:#{DAISY.join("|")})(?:-|\z)/

  test "views use layout classes only" do
    assert_empty offences, "Visual classes outside app/components/. Use a Ui:: component."
  end

  test "classifies tokens" do
    flagged = %w[ bg-base-100 hover:bg-ui-muted md:text-sm text-base-content font-medium rounded-box border-b shadow-sm btn btn-primary card-body input-sm uppercase ]
    allowed = %w[ flex grid gap-4 p-4 w-full max-w-4xl text-center text-left truncate sr-only hidden md:flex size-5 min-h-dvh ]

    assert_equal flagged, flagged.select { |token| offence?(token) }
    assert_empty allowed.select { |token| offence?(token) }
  end

  private
    def offences
      Rails.root.glob("app/views/**/*.erb").sort.filter_map do |path|
        count = class_tokens(path.read).count { |token| offence?(token) }
        [ path.relative_path_from(Rails.root).to_s, count ] if count.positive?
      end.to_h
    end

    # Values of `class="..."` and `class: "..."` / `class: [ "...", ... ]`; interpolated parts are dropped.
    def class_tokens(source)
      values = source.scan(/\bclass\s*(?:=|:|=>)\s*(?:"([^"]*)"|'([^']*)')/).flatten.compact
      values += source.scan(/\bclass\s*(?:=|:|=>)\s*\[([^\]]*)\]/).flatten
      values.flat_map { |value| value.gsub(/<%.*?%>|#\{.*?\}/m, " ").scan(/[^\s"',\[\]]+/) }
    end

    def offence?(token)
      utility = token.split(":").last.delete_prefix("!").delete_prefix("-").sub(%r{/\d+\z}, "")
      if utility.start_with?("text-")
        !LAYOUT_TEXT.include?(utility.delete_prefix("text-"))
      else
        utility.match?(PREFIXED) || utility == "border" || TYPE.include?(utility) || utility.match?(DAISY_CLASS)
      end
    end
end
