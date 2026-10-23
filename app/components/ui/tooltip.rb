module Ui
  # A short name for a control. The content is the control (a button, a link); the tip is a manual
  # popover placed by CSS anchor positioning, and ui--tooltip decides when it shows and wires it to
  # the control with aria-describedby. Nothing is only in the tip: without JS it stays hidden.
  class Tooltip < Base
    PLACEMENTS = {
      top: "[position-area:top]", bottom: "[position-area:bottom]", start: "[position-area:left]", end: "[position-area:right]"
    }.freeze
    TIP = "m-1.5 inset-auto w-max max-w-60 rounded-ui-md bg-ui-text px-2 py-1 font-ui text-ui-caption text-ui-bg shadow-ui-1 " \
          "#{Popover::FADE} #{Popover::FLIP}"

    def initialize(text:, placement: :top, open: false, **html)
      super(**html)
      raise ArgumentError, "#{self.class.name} needs a text" if text.blank?

      @text = text
      @placement = choice!(:placement, placement, PLACEMENTS.keys)
      @open = choice!(:open, open, [ true, false ])
      @uid = (@html[:id].presence || "ui-tooltip-#{SecureRandom.hex(4)}").to_s
    end

    def before_render
      raise ArgumentError, "#{self.class.name} needs content" if content.blank?
    end

    def call
      tag.span(**wrapper_attributes) { safe_join([ content, tip ]) }
    end

    private

    def anchor = "--#{@uid.gsub(/[^a-zA-Z0-9_-]/, "-")}"

    def wrapper_attributes
      root_attributes(class: "inline-flex", style: "anchor-name: #{anchor}",
                      data: { controller: "ui--tooltip", "ui--tooltip-open-value": (true if @open),
                              action: "pointerenter->ui--tooltip#enter pointerleave->ui--tooltip#leave focusin->ui--tooltip#focus focusout->ui--tooltip#blur keydown->ui--tooltip#key" }.compact)
    end

    def tip
      tag.span(@text, id: "#{@uid}-tip", role: "tooltip", popover: "manual", style: "position-anchor: #{anchor}",
               class: [ TIP, PLACEMENTS.fetch(@placement) ], data: { "ui--tooltip-target": "tip" })
    end
  end
end
