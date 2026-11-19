class AppShell
  # One link of the sidebar. The label is hidden in the rail and comes back as a tooltip there; the
  # link keeps it as its accessible name either way.
  class NavItem < ViewComponent::Base
    # px-2.5: the icon sits at the centre of the 56 px rail already, so it does not move while it collapses.
    LINK = "flex h-8 w-full items-center gap-2.5 rounded-ui-md px-2.5 text-ui-body text-ui-text-2 no-underline transition-colors duration-[120ms] ease-ui " \
           "hover:bg-ui-muted aria-[current=page]:bg-ui-muted aria-[current=page]:font-medium aria-[current=page]:text-ui-text #{Ui::Base::FOCUS_RING} #{Ui::Base::TOUCH_TARGET}"

    def initialize(key:, label:, path:, icon:, current: false, recent: nil)
      @key = key
      @go = AppShell::GO[key&.to_sym]
      @recent = recent
      @label = label
      @path = path
      @icon = icon
      @current = current
    end

    def call
      tag.li(class: "flex [&>span]:w-full") do
        render(Ui::Tooltip.new(text: @label, placement: :end)) { link }
      end
    end

    private

    def link
      link_to @path, class: LINK, aria: { label: @label, current: (@current ? "page" : nil) }, data: { nav_key: @key, nav_recent: @recent } do
        safe_join([ helpers.icon(@icon, class: "size-5 shrink-0", "aria-hidden": "true"),
                    tag.span(@label, class: [ "min-w-0 flex-1 truncate", AppShell::RAIL_FADE ]), go_hint ].compact)
      end
    end

    # The item's letter after G, shown only while G waits (AppShell::GO_HINT).
    def go_hint
      return unless @go

      tag.span(render(Ui::Kbd.new.with_content(@go)), class: AppShell::GO_HINT, aria: { hidden: true }, data: { go_hint: @go })
    end
  end
end
