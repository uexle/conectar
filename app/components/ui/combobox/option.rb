module Ui
  class Combobox
    # One choice in the list. It is also what a server view renders to answer a Combobox `src:`:
    # the controller reads the elements with role="option", their data-value and their text.
    class Option < Base
      ROOT = "group flex h-8 cursor-default items-center justify-between gap-2 rounded-ui-md px-2 font-ui text-ui-body text-ui-text " \
             "aria-selected:bg-ui-accent-soft data-active:bg-ui-muted #{TOUCH_TARGET}"

      def initialize(value:, label:, selected: false, **html)
        super(**html)
        raise ArgumentError, "#{self.class.name} needs a label" if label.blank?

        @value = value.to_s
        @label = label
        @selected = selected
      end

      def call
        tag.li(**root_attributes(role: "option", aria: { selected: @selected }, data: { value: @value }, class: ROOT)) do
          safe_join([ tag.span(@label, class: "min-w-0 truncate"), helpers.icon("check", class: "size-4 shrink-0 invisible group-aria-selected:visible", "aria-hidden": "true") ])
        end
      end
    end
  end
end
