module Ui
  # A 22 px pill (32 px with `size: :md`, beside a control) for a value: a relation (neutral, optionally a link), an enumeration (neutral with a
  # colored dot), a filter (accent-soft, with a remove control) or a mark ("New"). The meaning is in
  # the text; the color of the dot never carries it alone.
  class Chip < Base
    BASE = "inline-flex max-w-full items-center gap-1 rounded-full border font-ui text-ui-cell " \
           "transition-colors duration-[120ms] ease-ui"
    VARIANTS = {
      neutral: "border-ui-border bg-ui-bg text-ui-text",
      filter: "border-transparent bg-ui-accent-soft text-ui-text",
      brand: "border-transparent bg-ui-brand text-ui-text font-medium"
    }.freeze
    SIZES = { sm: "h-[22px] px-2", md: "h-8 px-3" }.freeze
    LINK = "min-w-0 truncate rounded-full no-underline hover:underline #{FOCUS_RING} max-sm:inline-flex max-sm:items-center #{TOUCH_TARGET}"
    REMOVE = "-my-px inline-flex shrink-0 items-center justify-center rounded-full text-ui-text-2 " \
             "transition-colors duration-[120ms] ease-ui hover:bg-ui-muted disabled:cursor-not-allowed disabled:text-ui-text-3 #{FOCUS_RING}"
    # Below sm the remove control sits on the TOUCH_PADDING edge, as far in as it sits on the pill's.
    REMOVE_SIZES = { sm: "-mr-2 size-[22px] max-sm:-mr-4", md: "-mr-1.5 size-6 max-sm:-mr-4" }.freeze
    REMOVE_KEYS = %i[label href data].freeze

    def initialize(variant: :neutral, size: :sm, tone: nil, href: nil, remove: nil, disabled: false, **html)
      super(**html)
      @variant = choice!(:variant, variant, VARIANTS.keys)
      @size = choice!(:size, size, SIZES.keys)
      @tone = tone
      @href = href.presence
      @remove = remove
      @disabled = disabled
      validate!
    end

    def before_render
      raise ArgumentError, "#{self.class.name} needs content" if content.blank?
    end

    def call
      return tag.a(label, href: @href, **root_attributes(class: classes("hover:bg-ui-muted #{FOCUS_RING} #{TOUCH_TARGET} #{TOUCH_PADDING}"))) if link_only?

      tag.span(**root_attributes(class: classes(("max-sm:min-h-11 #{TOUCH_PADDING}" if @remove)))) { safe_join([ dot, label_node, remove_node ]) }
    end

    private

    def validate!
      choice!(:tone, @tone, Status::TONES.keys) if @tone
      raise ArgumentError, "#{self.class.name}: tone: only goes with variant: :neutral" if @tone && @variant != :neutral
      raise ArgumentError, "#{self.class.name}: href: only goes with variant: :neutral" if @href && @variant != :neutral
      return unless @remove

      raise ArgumentError, "#{self.class.name}: remove: is a hash with label:, href: and data:" unless @remove.is_a?(Hash) && (@remove.keys - REMOVE_KEYS).empty?
      raise ArgumentError, "#{self.class.name}: remove: needs a label" if @remove[:label].blank?
      raise ArgumentError, "#{self.class.name}: variant: :brand cannot be removed" if @variant == :brand
    end

    def link? = @href && !@disabled

    def link_only? = link? && !@remove

    def classes(extra = nil) = [ BASE, SIZES.fetch(@size), VARIANTS.fetch(@variant), (@disabled ? "text-ui-text-3" : nil), extra ].compact

    def label = content

    def dot
      return unless @tone

      tag.span(class: "size-2 shrink-0 rounded-full #{Status::TONES.fetch(@tone)}", aria: { hidden: true })
    end

    # The label is a link only when the chip is also removable; otherwise the whole pill is the link.
    def label_node
      return tag.a(label, href: @href, class: LINK, data: { chip_label: true }) if link?

      tag.span(label, class: "min-w-0 truncate", data: { chip_label: true })
    end

    def remove_node
      return unless @remove

      icon = helpers.icon("x", class: "size-3", "aria-hidden": "true")
      attributes = { class: [ REMOVE, REMOVE_SIZES.fetch(@size), TOUCH_TARGET ], aria: { label: @remove[:label] }, data: @remove[:data] }
      return tag.a(icon, href: @remove[:href], **attributes) if @remove[:href] && !@disabled

      tag.button(icon, type: "button", disabled: @disabled || nil, **attributes)
    end
  end
end
