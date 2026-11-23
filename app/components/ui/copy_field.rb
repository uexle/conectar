module Ui
  # A read-only value with a button that copies it (clipboard Stimulus controller). The icon turns
  # into a check for 2 s and a live region tells screen readers the result.
  class CopyField < Base
    ROOT = "flex items-center gap-1.5"
    INPUT = "h-8 min-w-0 grow rounded-ui-md border border-ui-border-strong bg-ui-surface px-2.5 font-ui-mono text-ui-cell text-ui-text #{FOCUS_RING} max-sm:min-h-11"

    def initialize(value:, label:, disabled: false, button_html: {}, **html)
      super(**html)
      raise ArgumentError, "#{self.class.name} needs a value" if value.blank?
      raise ArgumentError, "#{self.class.name} needs a label" if label.blank?

      @value = value
      @label = label
      @disabled = disabled
      @button_html = button_html
    end

    private

    def field_attributes
      root_attributes(
        class: ROOT,
        data: { controller: "clipboard", clipboard_text_value: @value,
                clipboard_copied_value: t("ui.copy_field.copied"), clipboard_failed_value: t("ui.copy_field.failed") }
      )
    end
  end
end
