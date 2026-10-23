module Ui
  # A hairline. Horizontal is a real <hr>; with a label it is a separator with text in the middle.
  class Divider < Base
    ORIENTATIONS = %i[horizontal vertical].freeze
    LINE = "bg-ui-border"

    def initialize(orientation: :horizontal, label: nil, **html)
      super(**html)
      @orientation = choice!(:orientation, orientation, ORIENTATIONS)
      @label = label.presence
      raise ArgumentError, "#{self.class.name}: label: is only for the horizontal divider" if @label && @orientation == :vertical
    end

    def call
      return tag.hr(**root_attributes(class: "h-px w-full border-0 #{LINE}")) if @orientation == :horizontal && @label.nil?
      return tag.div(**root_attributes(role: "separator", aria: { orientation: "vertical" }, class: "w-px self-stretch #{LINE}")) if @orientation == :vertical

      tag.div(**root_attributes(role: "separator", aria: { label: @label }, class: "flex items-center gap-3")) do
        safe_join([ tag.span(class: "h-px flex-1 #{LINE}"), tag.span(@label, class: "font-ui-mono text-ui-kicker uppercase tracking-[0.06em] text-ui-text-3", aria: { hidden: true }), tag.span(class: "h-px flex-1 #{LINE}") ])
      end
    end
  end
end
