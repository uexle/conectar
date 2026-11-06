require "test_helper"

# Color, border, radius, shadow, type and daisyUI component classes belong inside app/components/
# (docs/reference/style.md). The only views that still carry them are the landing's (app/views/home/*,
# layouts/portal and layouts/_portal_navbar), a declared exception until its redesign: the baseline holds
# how many each one has and can only go down, so any other view starts, and stays, at zero.
# After removing classes, rewrite it and check in the diff that no number went up:
# UI_LINT_UPDATE=1 bin/rails test test/views/ui_class_lint_test.rb
class UiClassLintTest < ActiveSupport::TestCase
  BASELINE = Rails.root.join("test/views/ui_class_lint_baseline.yml")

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

  test "views use no color, border, radius, shadow, type or daisyUI class beyond the baseline" do
    counts = offences
    return update_baseline(counts) if ENV["UI_LINT_UPDATE"]

    baseline = YAML.load_file(BASELINE) || {}
    grown = counts.select { |file, count| count > baseline.fetch(file, 0) }
    shrunk = baseline.select { |file, count| counts.fetch(file, 0) < count }

    assert_empty grown, "New classes outside app/components/ (view: now > baseline). Use a Ui:: component."
    assert_empty shrunk, "Fewer classes than the baseline: lower it with UI_LINT_UPDATE=1."
  end

  test "baseline only names views that exist" do
    missing = (YAML.load_file(BASELINE) || {}).keys.reject { |file| Rails.root.join(file).file? }

    assert_empty missing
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

    def update_baseline(counts)
      BASELINE.write("# Landing exception (app/views/home/*, layouts/portal, layouts/_portal_navbar): count of color, border, radius, shadow, type and daisyUI classes per view; it only goes down.\n#{counts.to_yaml.delete_prefix("---\n")}")
    end
end
