module Ui
  # A one-time code in six boxes over one text field. The field has the name (`code` by default) and
  # is what a browser without JS shows and sends; ui--code-input hides it, shows the boxes and keeps
  # the field filled with their digits, so the form still sends one parameter with the six digits.
  # Only digits enter; a paste in any box fills all six; Backspace in an empty box goes back; the
  # sixth digit submits the form once. `label_hidden: true` keeps the label for a screen reader only,
  # when the text around already says what the code is.
  class CodeInput < Base
    LENGTH = 6
    BOX = "h-12 w-full min-w-0 rounded-ui-md border border-ui-border-strong bg-ui-surface text-center font-ui-mono text-[20px] " \
          "text-ui-text tabular-nums caret-ui-accent transition-colors duration-[120ms] ease-ui aria-invalid:border-ui-danger #{FOCUS_RING}"

    def initialize(label:, name: "code", id: nil, hint: nil, error: nil, autofocus: false, label_hidden: false, **html)
      super(**html)
      raise ArgumentError, "#{self.class.name} needs a label" if label.blank?

      @label = label
      @name = name.to_s
      @id = Control.resolve_id(form: nil, attribute: nil, name: @name, id:)
      @hint = hint.presence
      @error = error.presence
      @autofocus = autofocus
      @label_hidden = label_hidden
    end

    private

    def label_id = "#{@id}-label"

    def hint_id = "#{@id}-hint"

    def error_id = "#{@id}-error"

    def describedby = [ (hint_id if @hint), (error_id if @error) ].compact.join(" ").presence

    def aria = { describedby:, invalid: (true if @error) }.compact

    def root = root_attributes(data: { controller: "ui--code-input" }, class: "flex flex-col gap-1.5 font-ui")

    # Without JS: one field, like the code field before the boxes (spaces allowed, "123 456").
    def field_attributes
      {
        type: :text, name: @name, id: @id, required: true, autofocus: (true if @autofocus), maxlength: LENGTH + 1,
        inputmode: :numeric, pattern: "[0-9 ]*", autocomplete: "one-time-code", aria:,
        data: { "ui--code-input-target": "field" },
        class: [ Control::SURFACE, Control::SIZES.fetch(:lg), "tracking-[0.3em] tabular-nums" ]
      }
    end

    def group_attributes
      { role: "group", hidden: true, aria: { labelledby: label_id }.merge(aria.except(:invalid)),
        data: { "ui--code-input-target": "group" }, class: "grid grid-cols-6 gap-2" }
    end

    def box_attributes(index)
      {
        type: :text, id: "#{@id}-#{index + 1}", inputmode: :numeric, autocomplete: (index.zero? ? "one-time-code" : "off"),
        aria: { label: t("ui.code_input.digit", position: index + 1, total: LENGTH), invalid: (true if @error) }.compact,
        data: { "ui--code-input-target": "digit", action: "input->ui--code-input#input keydown->ui--code-input#keydown paste->ui--code-input#paste focus->ui--code-input#select" },
        class: BOX
      }
    end
  end
end
