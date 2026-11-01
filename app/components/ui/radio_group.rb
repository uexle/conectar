module Ui
  # Single choice in a vertical list of native radios. Ui::SegmentedControl is the compact case.
  # `cards: true` draws each option as a card with a second line (D5): an option is then
  # [text, value, { description:, disabled:, mark: }], and a disabled one says why in its description;
  # `mark:` is a short chip at the end of the card ("Soon").
  class RadioGroup < Control
    RADIO = "m-0 size-4 shrink-0 cursor-pointer accent-ui-accent disabled:cursor-not-allowed #{FOCUS_RING}"
    CARD = "flex w-full cursor-pointer items-start gap-3 rounded-ui-lg border border-ui-border px-3 py-2.5 text-ui-body text-ui-text " \
           "transition-colors duration-[120ms] ease-ui has-checked:border-ui-accent has-checked:bg-ui-accent-soft " \
           "has-disabled:cursor-not-allowed has-disabled:text-ui-text-3"

    def initialize(label:, options:, selected: nil, hint: nil, error: nil, cards: false, **args)
      super(value: selected, **args)
      raise ArgumentError, "#{self.class.name} needs a label" if label.blank?
      raise ArgumentError, "#{self.class.name} needs 2 or more options" if options.size < 2

      @label = label
      @options = options
      @hint = hint.presence
      @error = error.presence
      @cards = cards
    end

    private

    def hint_id = "#{field_id}-hint"

    def error_id = "#{field_id}-error"

    def option_details(option) = option[2] || {}

    def checked?(value) = !field_value.nil? && field_value.to_s == value.to_s

    def group_attributes
      describedby = [ (hint_id if @hint), (error_id if @error) ].compact.join(" ")
      own = { id: field_id, class: "flex min-w-0 flex-col gap-2 border-0 p-0 font-ui" }
      own[:aria] = { describedby: describedby.presence, invalid: (true if @error) }.compact
      root_attributes(own)
    end
  end
end
