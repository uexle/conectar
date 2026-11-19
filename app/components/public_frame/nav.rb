class PublicFrame
  # The public navigation: 64 px from md, fixed on top with a hairline under it. Lockup, Product ·
  # API · Pricing · Docs, then Log in (ghost) and Create account (neutral), or Dashboard when signed
  # in. Below md, 56 px: lockup, Create account (36 px) and a 44 px menu button that opens a full
  # sheet (a modal dialog: Esc closes it and the focus goes back to the button).
  class Nav < ViewComponent::Base
    LINK = "rounded-ui-sm text-ui-body text-ui-text-2 no-underline transition-colors duration-[120ms] ease-ui hover:text-ui-text " \
           "aria-[current=page]:font-medium aria-[current=page]:text-ui-text #{Ui::Base::FOCUS_RING}".freeze
    GHOST = "#{Ui::Button::BASE} #{Ui::Button::VARIANTS[:ghost]} h-8 px-3 text-ui-body".freeze
    # 36 px in the narrow bar, 32 from md.
    PRIMARY = "#{Ui::Button::BASE} #{Ui::Button::VARIANTS[:default]} h-9 px-3 text-ui-body md:h-8".freeze
    SQUARE = "inline-flex size-11 shrink-0 cursor-pointer items-center justify-center rounded-ui-md text-ui-text " \
             "transition-colors duration-[120ms] ease-ui hover:bg-ui-muted #{Ui::Base::FOCUS_RING}".freeze
    SHEET = "m-0 h-dvh max-h-none w-full max-w-full flex-col bg-ui-bg p-0 text-ui-text open:flex backdrop:bg-transparent"
    SHEET_LINK = "flex h-14 items-center justify-between text-ui-page font-medium text-ui-text no-underline #{Ui::Base::FOCUS_RING}".freeze
    # Full width, 44 px: the sheet's account actions.
    WIDE = "#{Ui::Button::BASE} h-11 w-full px-4 text-ui-body".freeze
    SHEET_ID = "public-menu"

    def initialize(signed_in:, current: nil)
      @signed_in = signed_in
      @current = current
    end

    private

    # The landing's anchors that exist today; #536 remaps them.
    def links
      [
        { key: :product, href: "/#product" },
        { key: :api, href: "/#documentation" },
        { key: :pricing, href: "/#pricing" },
        { key: :docs, href: helpers.docs_path }
      ].map { |link| link.merge(label: t("public_frame.nav.#{link[:key]}"), current: link[:key] == @current) }
    end

    def link_attributes(link, classes)
      { class: classes, aria: { current: ("page" if link[:current]) } }
    end
  end
end
