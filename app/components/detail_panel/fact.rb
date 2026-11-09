# A line of a DetailPanel section, one measure: 44 px at least, the term in 128 px, the value (it wraps
# inside its column) and, on the right, an action ("Set new"). A hairline between lines, none after the last.
# `data-fact` marks the line for tests, which read the lines without leaning on their classes.
class DetailPanel::Fact < ViewComponent::Base
  renders_one :action

  # `mono:` sets the value in the mono face (a slug, a code). `href:` makes the value itself the way
  # to its page (a plan to the plans), in accent with a small caret: no third column for "See".
  def initialize(term:, divider: true, mono: false, href: nil)
    @mono = mono
    @href = href
    @term = term
    @divider = divider
  end

  def call
    tag.div(class: class_names("flex min-h-11 items-center gap-3 py-1.5 font-ui text-ui-cell", "border-b border-ui-border last:border-b-0": @divider), data: { fact: "" }) do
      safe_join([
        tag.span(@term, class: "w-32 shrink-0 text-ui-text-2"),
        tag.span(value, class: class_names("min-w-0 flex-1 break-words text-ui-text", "font-ui-mono": @mono)),
        (tag.span(action, class: "shrink-0") if action?)
      ].compact)
    end
  end

  private

  def value
    return content unless @href

    render(Ui::Link.new(href: @href)) do
      safe_join([ content, helpers.icon("caret-right", class: "ml-0.5 inline size-3.5 align-[-2px]", "aria-hidden": "true") ])
    end
  end
end
