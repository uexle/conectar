module Ui
  # Native checkbox with its label on the right by default. `stacked: true` aligns it with
  # Ui::Field in a form grid. With a form it sends a hidden "0" before the checkbox.
  class Checkbox < Control
    CONTROL = "m-0 size-4 shrink-0 cursor-pointer accent-ui-accent disabled:cursor-not-allowed #{FOCUS_RING}"

    def initialize(label:, checked: false, value: "1", hint: nil, error: nil, stacked: false, **args)
      super(**args)
      raise ArgumentError, "#{self.class.name} needs a label" if label.blank?

      @label = label
      @checked_option = checked
      @checkbox_value = value
      @hint = hint.presence
      @error = error.presence
      @stacked = stacked
    end

    private

    def checked? = @form ? ActiveModel::Type::Boolean.new.cast(field_value) : @checked_option

    def hint_id = "#{field_id}-hint"

    def error_id = "#{field_id}-error"

    def control_class = CONTROL

    def root_class = nil

    def label_class
      @stacked ? "grid w-fit grid-rows-[auto_2rem] gap-1.5" : "flex w-fit gap-2"
    end

    # Control width plus the 8 px gap, so the hint and error line up with the label text.
    def text_indent = ("pl-6" unless @stacked)

    def control_attributes
      describedby = [ (hint_id if @hint), (error_id if @error) ].compact.join(" ")
      own = { type: :checkbox, name: field_name, id: field_id, value: @checkbox_value, checked: checked? || nil,
              disabled: disabled_attribute, class: control_class }
      own[:aria] = { describedby: describedby.presence, invalid: (true if @error) }.compact
      root_attributes(own)
    end
  end
end
