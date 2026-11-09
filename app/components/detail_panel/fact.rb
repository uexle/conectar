# A line of a DetailPanel section, one measure: 44 px at least, the term in 128 px, the value (it wraps
# inside its column) and, on the right, an action ("Set new"). A hairline between lines, none after the last.
class DetailPanel::Fact < ViewComponent::Base
  renders_one :action

  # `mono:` sets the value in the mono face (a slug, a code).
  def initialize(term:, divider: true, mono: false)
    @mono = mono
    @term = term
    @divider = divider
  end

  def call
    tag.div(class: class_names("flex min-h-11 items-center gap-3 py-1.5 font-ui text-ui-cell", "border-b border-ui-border last:border-b-0": @divider)) do
      safe_join([
        tag.span(@term, class: "w-32 shrink-0 text-ui-text-2"),
        tag.span(content, class: class_names("min-w-0 flex-1 break-words text-ui-text", "font-ui-mono": @mono)),
        (tag.span(action, class: "shrink-0") if action?)
      ].compact)
    end
  end
end
