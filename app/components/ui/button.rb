module Ui
  class Button < Base
    BASE = "inline-flex shrink-0 items-center justify-center gap-1.5 whitespace-nowrap rounded-ui-md border font-ui " \
           "no-underline cursor-pointer transition-colors duration-[120ms] ease-ui " \
           "disabled:pointer-events-none disabled:opacity-50 aria-disabled:pointer-events-none aria-disabled:opacity-50 " \
           "#{FOCUS_RING} #{TOUCH_TARGET}"
    VARIANTS = {
      default: "border-transparent bg-ui-text text-ui-bg font-medium hover:brightness-95",
      accent: "border-transparent bg-ui-accent text-ui-on-accent font-medium hover:bg-ui-accent-hover",
      secondary: "border-ui-border bg-ui-surface text-ui-text font-medium hover:brightness-95",
      ghost: "border-transparent bg-transparent text-ui-text-2 font-normal hover:bg-ui-muted",
      danger: "border-ui-border bg-ui-surface text-ui-danger font-medium hover:brightness-95"
    }.freeze
    SIZES = {
      sm: "h-7 px-2.5 text-ui-cell",
      md: "h-8 px-3 text-ui-body",
      lg: "h-10 px-4 text-ui-body"
    }.freeze
    TYPES = %i[button submit].freeze

    def initialize(variant: :default, size: :md, type: :button, href: nil, icon: nil, loading: false, disabled: false, **html)
      super(**html)
      @variant = choice!(:variant, variant, VARIANTS.keys)
      @size = choice!(:size, size, SIZES.keys)
      @type = choice!(:type, type, TYPES)
      @href = href.presence
      @icon = icon
      @loading = loading
      @disabled = disabled
    end

    def before_render
      raise ArgumentError, "#{self.class.name} needs content" if content.blank? && !icon_only?
    end

    private

    def icon_only? = false

    def inactive? = @disabled || @loading

    # A submit button looks like `loading:` while Turbo sends its form (the form is aria-busy and
    # Turbo disables the submitter, so a second click sends nothing). A button outside its form
    # (`form:`, a section's footer) has only the disabled state to go by.
    def busy_spinner? = !@href && @type == :submit

    def tag_name = @href ? :a : :button

    def size_classes = SIZES.fetch(@size)

    def element_attributes
      root_attributes(own_attributes.merge(class: [ BASE, VARIANTS.fetch(@variant), size_classes ]))
    end

    def own_attributes
      attrs = {}
      attrs[:aria] = { busy: true } if @loading
      if @href
        if inactive?
          attrs.merge!(role: "link", tabindex: -1)
          attrs[:aria] = (attrs[:aria] || {}).merge(disabled: true)
        else
          attrs[:href] = @href
        end
      else
        attrs[:type] = @type
        attrs[:disabled] = true if inactive?
      end
      attrs
    end
  end
end
