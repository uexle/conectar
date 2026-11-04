# A line of a DetailPanel section: the term, the value and, on the right, an action ("Set new").
class DetailPanel::Fact < ViewComponent::Base
  renders_one :action

  def initialize(term:, divider: true, compact: false)
    @term = term
    @divider = divider
    @compact = compact
  end

  def call
    tag.div(class: class_names("flex items-center gap-3 font-ui text-ui-cell", @compact ? "py-0.5" : "min-h-11 py-1.5", "border-b border-ui-border last:border-b-0": @divider)) do
      safe_join([
        tag.span(@term, class: "w-32 shrink-0 text-ui-text-2"),
        tag.span(content, class: "min-w-0 flex-1 break-words text-ui-text"),
        (tag.span(action, class: "shrink-0") if action?)
      ].compact)
    end
  end
end
