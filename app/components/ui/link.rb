module Ui
  class Link < Base
    strip_trailing_whitespace

    LINK = "rounded-ui-sm text-ui-accent underline underline-offset-2 transition-colors duration-[120ms] ease-ui hover:text-ui-accent-hover #{FOCUS_RING}"
    DISABLED = "rounded-ui-sm text-ui-text-3 cursor-not-allowed"

    def initialize(href:, external: false, disabled: false, standalone: false, **html)
      super(**html)
      raise ArgumentError, "#{self.class.name} needs href" if href.blank?

      @href = href
      @external = external
      @disabled = disabled
      @standalone = standalone
    end

    private

    def link_class = [ LINK, ("max-sm:inline-flex max-sm:items-center #{TOUCH_TARGET}" if @standalone) ]

    def link_attributes
      if @disabled
        root_attributes(role: "link", aria: { disabled: true }, class: DISABLED)
      elsif @external
        root_attributes(href: @href, target: "_blank", rel: "noopener noreferrer", class: link_class)
      else
        root_attributes(href: @href, class: link_class)
      end
    end
  end
end
