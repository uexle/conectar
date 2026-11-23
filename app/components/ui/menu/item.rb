module Ui
  class Menu
    class Item < Base
      ROOT = "flex h-8 w-full cursor-default items-center gap-2 rounded-ui-md px-2 text-left text-ui-body no-underline " \
             "hover:bg-ui-muted focus-visible:bg-ui-muted focus-visible:outline-2! focus-visible:-outline-offset-2 focus-visible:outline-ui-accent! " \
             "aria-disabled:pointer-events-none aria-disabled:text-ui-text-3 #{TOUCH_TARGET}"
      TONES = { default: "text-ui-text", danger: "text-ui-danger" }.freeze

      def initialize(label:, href: nil, data: nil, icon: nil, shortcut: nil, detail: nil, tone: :default, disabled: false, current: false, method: nil, **html)
        super(**html)
        raise ArgumentError, "#{self.class.name} needs a label" if label.blank?

        @label = label
        @href = href.presence
        @data = data
        @icon = icon
        @shortcut = shortcut.presence
        @detail = detail.presence
        @tone = choice!(:tone, tone, TONES.keys)
        @disabled = disabled
        @current = current
        @method = method
      end

      def call
        attributes = root_attributes(role: "menuitem", tabindex: -1, class: [ ROOT, TONES.fetch(@tone) ], data: @data)
        attributes[:aria] = (attributes[:aria] || {}).merge(disabled: true) if @disabled
        attributes[:aria] = (attributes[:aria] || {}).merge(current: "true") if @current
        # A form, so it works without JS (log out is a DELETE).
        return helpers.button_to(@href, method: @method, form: { class: "contents" }, **attributes) { inner } if @href && @method && !@disabled
        return tag.a(inner, href: (@href unless @disabled), **attributes) if @href

        tag.button(inner, type: "button", **attributes)
      end

      private

      def inner
        safe_join([ icon, tag.span(@label, class: [ "min-w-0 flex-1 truncate", ("font-medium" if @current) ]),
                  (tag.span(@detail, class: "max-w-32 shrink-0 truncate text-ui-caption text-ui-text-3", data: { menu_detail: true }) if @detail), (render(Kbd.new) { @shortcut } if @shortcut), (helpers.icon("check", class: "size-4 shrink-0", "aria-hidden": "true") if @current) ])
      end

      # Items without an icon keep their text aligned with the ones that have it, by the caller giving all or none.
      def icon = @icon && helpers.icon(@icon, class: "size-4 shrink-0", "aria-hidden": "true")
    end
  end
end
