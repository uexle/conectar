module Ui
  # Navigation tabs: every tab is a URL (no JS, no tablist role). The current one is marked with
  # aria-current; a Turbo Frame target goes on a tab as `data: { turbo_frame: ... }`.
  class Tabs < Base
    WRAP = "border-b border-ui-border"
    # overflow-x: auto also clips vertically; the 4 px of padding (cancelled by the negative margin) leave room for the ring.
    # The row scrolls without a bar (the cut tab at the edge says there is more), and ui--tabs keeps the current one in view.
    NAV = "-my-1 flex gap-5 overflow-x-auto px-4 py-1 font-ui text-ui-body [scrollbar-width:none]"

    class Tab < Base
      # px-1/-mx-1: side room so the ring (2 px offset + 2 px) is not clipped by the nav's overflow.
      LINK = "-mx-1 inline-flex h-10 shrink-0 items-center gap-1.5 whitespace-nowrap border-b-2 px-1 text-ui-body no-underline " \
             "transition-colors duration-[120ms] ease-ui #{FOCUS_RING} #{TOUCH_TARGET}"
      CURRENT = "border-ui-text font-medium text-ui-text"
      IDLE = "border-transparent text-ui-text-2 hover:text-ui-text"
      DISABLED = "border-transparent text-ui-text-3 cursor-not-allowed"

      def initialize(href:, current: false, count: nil, disabled: false, **html)
        super(**html)
        @href = href
        @current = current
        @count = count
        @disabled = disabled
      end

      def current? = @current

      def call
        content_tag :a, link_attributes do
          safe_join([ content, (tag.span(helpers.number_with_delimiter(@count), class: "text-ui-caption text-ui-text-3 tabular-nums") if @count) ].compact, " ")
        end
      end

      private

      def link_attributes
        if @disabled
          root_attributes(role: "link", aria: { disabled: true }, class: [ LINK, DISABLED ])
        else
          own = { href: @href, class: [ LINK, @current ? CURRENT : IDLE ] }
          own[:aria] = { current: "page" } if @current
          root_attributes(own)
        end
      end
    end

    renders_many :tabs, Tab

    # `bleed:` on an edge-to-edge page: the tabs line up with the page header (px-4, md:px-6).
    def initialize(label:, bleed: false, **html)
      super(**html)
      @bleed = bleed
      raise ArgumentError, "#{self.class.name} needs a label" if label.blank?

      @label = label
    end

    def before_render
      raise ArgumentError, "#{self.class.name} accepts only one current tab" if tabs.count(&:current?) > 1
    end

    def render? = tabs.any?

    private

    def nav_attributes = root_attributes(aria: { label: @label }, class: [ NAV, ("md:px-6" if @bleed) ], data: { controller: "ui--tabs" })
  end
end
