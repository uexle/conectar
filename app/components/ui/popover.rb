module Ui
  # A floating panel tied to a trigger. The browser does the layering, light dismiss, Esc and focus
  # return (popover="auto"), and CSS anchor positioning does the placing and the flip; ui--popover
  # names the anchor (through the CSSOM: the CSP has no 'unsafe-inline', so a style="" is dropped),
  # keeps the trigger's aria-expanded in step and shows the panel when `open:` asks for it.
  class Popover < Base
    PLACEMENTS = {
      bottom_start: "[position-area:bottom_span-right]",
      bottom_end: "[position-area:bottom_span-left]",
      top_start: "[position-area:top_span-right]",
      top_end: "[position-area:top_span-left]"
    }.freeze
    # Hidden by the browser until it is open; the opacity transition needs the discrete display/overlay ones.
    FADE = "opacity-0 transition-[opacity,display,overlay] transition-discrete duration-[160ms] ease-ui " \
           "[&:popover-open]:opacity-100 starting:[&:popover-open]:opacity-0 motion-reduce:duration-[160ms]"
    # Next to the trigger, else on the opposite side, else mirrored, else both (a trigger in the corner).
    FLIP = "[position-try-fallbacks:flip-block,flip-inline,flip-block_flip-inline]"
    # `match_width:`: never narrower than the trigger (nor than 12rem, for a trigger that is a rail).
    MATCH_WIDTH = "min-w-[max(anchor-size(width),12rem)]"
    PANEL = "mx-0 my-1 inset-auto w-max max-w-80 max-h-[60vh] overflow-auto rounded-ui-lg border border-ui-border bg-ui-surface " \
            "p-3 font-ui text-ui-body text-ui-text shadow-ui-1 #{FADE}"

    renders_one :trigger, ->(label:, icon: nil, variant: :secondary, size: :md, disabled: false) {
      attributes = { variant:, size:, disabled:, popovertarget: panel_id, aria: { expanded: false, haspopup: haspopup } }
      icon ? IconButton.new(icon:, label:, **attributes) : Button.new(**attributes).with_content(label)
    }

    # For a trigger that is not a Button (the project switcher, the account): the caller draws the
    # element and points it at the panel with `popovertarget="<id>-panel"` and aria-haspopup.
    renders_one :trigger_element

    def initialize(label:, placement: :bottom_start, open: false, full_width: false, match_width: false, **html)
      super(**html)
      raise ArgumentError, "#{self.class.name} needs a label" if label.blank?

      @label = label
      @placement = choice!(:placement, placement, PLACEMENTS.keys)
      @open = choice!(:open, open, [ true, false ])
      @full_width = choice!(:full_width, full_width, [ true, false ])
      @match_width = choice!(:match_width, match_width, [ true, false ])
      @uid = (@html[:id].presence || "ui-popover-#{SecureRandom.hex(4)}").to_s
    end

    def before_render
      raise ArgumentError, "#{self.class.name} needs a trigger (with_trigger)" unless trigger? || trigger_element?
      raise ArgumentError, "#{self.class.name} needs content" unless body?
    end

    private

    def body? = content.present?

    def haspopup = "dialog"

    def panel_body = content

    def min_width = (MATCH_WIDTH if @match_width)

    def panel_id = "#{@uid}-panel"

    def anchor = "--#{@uid.gsub(/[^a-zA-Z0-9_-]/, "-")}"

    def controllers = "ui--popover"

    def wrapper_attributes
      root_attributes(class: (@full_width ? "flex w-full" : "inline-flex"), data: { controller: controllers, "ui--popover-open-value": (true if @open), "ui--popover-anchor-value": anchor }.compact)
    end

    # An open panel in the catalog is "manual": several can be open at once and none closes the others.
    def panel_attributes
      { id: panel_id, popover: (@open ? "manual" : "auto"), role: "dialog", aria: { label: @label },
        class: [ self.class::PANEL, min_width, PLACEMENTS.fetch(@placement), FLIP ],
        data: { "ui--popover-target": "panel", action: "toggle->ui--popover#sync" } }
    end
  end
end
