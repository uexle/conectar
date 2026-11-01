# A line of a DetailPanel section: the term, the value and, on the right, an action ("Set new").
class DetailPanel::Fact < ViewComponent::Base
  renders_one :action

  def initialize(term:)
    @term = term
  end

  def call
    tag.div(class: "flex min-h-11 items-center gap-3 border-b border-ui-border py-1.5 last:border-b-0 font-ui text-ui-cell") do
      safe_join([
        tag.span(@term, class: "w-32 shrink-0 text-ui-text-2"),
        tag.span(content, class: "min-w-0 flex-1 text-ui-text"),
        (tag.span(action, class: "shrink-0") if action?)
      ].compact)
    end
  end
end
