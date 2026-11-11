# Base of every Ui:: primitive. Extra HTML attributes (id, data, aria, title, form, name...) go to
# the root element; `class:` and `style:` are refused, because variants are arguments and never
# classes from outside (docs/reference/style.md, ADR 0009).
module Ui
  class Base < ViewComponent::Base
    # 2 px accent ring, 2 px away, on keyboard focus only.
    FOCUS_RING = "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-ui-accent"
    TOUCH_TARGET = "max-sm:min-h-11 max-sm:min-w-11"
    # Below sm, a control with a label that grows to 44 px widens its sides to keep the proportion.
    TOUCH_PADDING = "max-sm:px-4"
    # The 44 px target as a pseudo-element, for a control that keeps its 32 px look below sm (a tool in
    # the top bar, a pill over the canvas).
    INSET_TOUCH_TARGET = "max-sm:relative max-sm:min-w-11 max-sm:after:absolute max-sm:after:inset-x-0 " \
                         "max-sm:after:top-1/2 max-sm:after:h-11 max-sm:after:-translate-y-1/2"

    # A list that is being replaced dims to 60 % while aria-busy (a search, a page of the grid).
    BUSY = "transition-opacity duration-[120ms] ease-ui aria-busy:opacity-60"

    def initialize(**html)
      refused = html.keys & %i[class style]
      raise ArgumentError, "#{self.class.name} does not accept #{refused.map { |key| "#{key}:" }.join(", ")}; use the variant arguments" if refused.any?

      @html = html
    end

    private

    # The component's own attributes win; nested aria/data hashes are merged with the caller's.
    def root_attributes(own)
      @html.deep_merge(own)
    end

    def choice!(name, value, allowed)
      return value if allowed.include?(value)

      raise ArgumentError, "#{name}: #{value.inspect} is not one of #{allowed.map(&:inspect).join(", ")}"
    end
  end
end
