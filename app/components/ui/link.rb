module Ui
  class Link < Base
    strip_trailing_whitespace

    LINK = "rounded-ui-sm text-ui-accent no-underline transition-colors duration-[120ms] ease-ui hover:text-ui-accent-hover #{FOCUS_RING}"
    DISABLED = "rounded-ui-sm text-ui-text-3 cursor-not-allowed"

    def initialize(href:, external: false, disabled: false, **html)
      super(**html)
      raise ArgumentError, "#{self.class.name} needs href" if href.blank?

      @href = href
      @external = external
      @disabled = disabled
    end

    private

    def link_attributes
      if @disabled
        root_attributes(role: "link", aria: { disabled: true }, class: DISABLED)
      elsif @external
        root_attributes(href: @href, target: "_blank", rel: "noopener noreferrer", class: LINK)
      else
        root_attributes(href: @href, class: LINK)
      end
    end
  end
end
