module Ui
  class Menu
    class Item < Base
      # `!`: application.css has a global `[tabindex="-1"]:focus-visible { outline: none }` (landing) that would hide the ring on these items.
      ROOT = "flex h-8 w-full cursor-default items-center gap-2 rounded-ui-md px-2 text-left text-ui-body no-underline " \
             "hover:bg-ui-muted focus-visible:bg-ui-muted focus-visible:outline-2! focus-visible:-outline-offset-2 focus-visible:outline-ui-accent! " \
             "aria-disabled:pointer-events-none aria-disabled:text-ui-text-3"
      TONES = { default: "text-ui-text", danger: "text-ui-danger" }.freeze

      def initialize(label:, href: nil, data: nil, icon: nil, shortcut: nil, tone: :default, disabled: false, **html)
        super(**html)
        raise ArgumentError, "#{self.class.name} needs a label" if label.blank?

        @label = label
        @href = href.presence
        @data = data
        @icon = icon
        @shortcut = shortcut.presence
        @tone = choice!(:tone, tone, TONES.keys)
        @disabled = disabled
      end

      def call
        attributes = root_attributes(role: "menuitem", tabindex: -1, class: [ ROOT, TONES.fetch(@tone) ], data: @data)
        attributes[:aria] = (attributes[:aria] || {}).merge(disabled: true) if @disabled
        return tag.a(inner, href: (@href unless @disabled), **attributes) if @href

        tag.button(inner, type: "button", **attributes)
      end

      private

      def inner
        safe_join([ icon, tag.span(@label, class: "min-w-0 flex-1 truncate"), (render(Kbd.new) { @shortcut } if @shortcut) ])
      end

      # Items without an icon keep their text aligned with the ones that have it, by the caller giving all or none.
      def icon = @icon && helpers.icon(@icon, class: "size-4 shrink-0", "aria-hidden": "true")
    end
  end
end
