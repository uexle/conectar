module Ui
  # Single choice in a vertical list of native radios. Ui::SegmentedControl is the compact case.
  class RadioGroup < Control
    RADIO = "m-0 size-4 shrink-0 cursor-pointer accent-ui-accent disabled:cursor-not-allowed #{FOCUS_RING}"

    def initialize(label:, options:, selected: nil, hint: nil, error: nil, **args)
      super(value: selected, **args)
      raise ArgumentError, "#{self.class.name} needs a label" if label.blank?
      raise ArgumentError, "#{self.class.name} needs 2 or more options" if options.size < 2

      @label = label
      @options = options
      @hint = hint.presence
      @error = error.presence
    end

    private

    def hint_id = "#{field_id}-hint"

    def error_id = "#{field_id}-error"

    def checked?(value) = !field_value.nil? && field_value.to_s == value.to_s

    def group_attributes
      describedby = [ (hint_id if @hint), (error_id if @error) ].compact.join(" ")
      own = { id: field_id, class: "flex min-w-0 flex-col gap-2 border-0 p-0 font-ui" }
      own[:aria] = { describedby: describedby.presence, invalid: (true if @error) }.compact
      root_attributes(own)
    end
  end
end
