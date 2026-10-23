module Ui
  # One file. A label is the drop area, tied to a native file input that is visually hidden but
  # focusable, so clicking or Enter/Space opens the picker and the form submits it without JS.
  # ui--file-drop adds the dragging state and the chosen file name.
  class FileDrop < Control
    AREA = "flex w-full cursor-pointer flex-col items-center gap-1 rounded-ui-md border border-ui-border-strong bg-ui-surface px-4 py-6 " \
           "text-center font-ui text-ui-cell text-ui-text-2 transition-colors duration-[120ms] ease-ui " \
           "data-dragging:border-ui-accent data-dragging:bg-ui-accent-soft has-aria-invalid:border-ui-danger " \
           "has-disabled:cursor-not-allowed has-disabled:text-ui-text-3 " \
           "has-focus-visible:outline-2 has-focus-visible:outline-offset-2 has-focus-visible:outline-ui-accent"

    def initialize(current: nil, **args)
      super(**args)
      @current = current
    end

    private

    def current_name
      return @current if @current.present?
      return unless @form && @attribute

      attachment = @form.object&.public_send(@attribute)
      attachment.filename.to_s if attachment.respond_to?(:attached?) && attachment.attached?
    end

    def input_attributes
      root_attributes(
        type: :file, name: field_name, id: field_id, disabled: disabled_attribute, class: "sr-only",
        data: { "ui--file-drop-target": "input", action: "change->ui--file-drop#change" }
      )
    end

    def area_actions
      "dragenter->ui--file-drop#over dragover->ui--file-drop#over dragleave->ui--file-drop#leave drop->ui--file-drop#drop"
    end
  end
end
