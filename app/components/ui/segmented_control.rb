module Ui
  # Single choice among 2 to 5 options, native radios so it submits inside a <form> without JS.
  class SegmentedControl < Base
    TRACK = "inline-flex gap-0.5 rounded-ui-lg border bg-ui-surface p-0.5 font-ui"
    OPTION = "inline-flex cursor-pointer items-center rounded-ui-md px-2.5 text-ui-text-2 transition-colors duration-[120ms] ease-ui " \
             "has-checked:bg-ui-muted has-checked:font-medium has-checked:text-ui-text " \
             "has-focus-visible:outline-2 has-focus-visible:outline-offset-2 has-focus-visible:outline-ui-accent " \
             "has-disabled:cursor-not-allowed has-disabled:opacity-50"
    SIZES = { sm: "h-7 text-ui-cell", md: "h-8 text-ui-body" }.freeze

    def initialize(name:, label:, options:, selected: nil, size: :sm, disabled: false, error: nil, **html)
      super(**html)
      raise ArgumentError, "#{self.class.name} needs 2 to 5 options" unless (2..5).cover?(options.size)
      raise ArgumentError, "#{self.class.name} needs a label" if label.blank?

      @name = name
      @label = label
      @options = options
      @selected = selected
      @size = choice!(:size, size, SIZES.keys)
      @disabled = disabled
      @error = error.presence
    end

    private

    def error_id = "#{@name.to_s.parameterize}-error"

    def group_attributes
      own = { role: "radiogroup", aria: { label: @label }, class: [ TRACK, @error ? "border-ui-danger" : "border-ui-border" ] }
      own[:aria].merge!(invalid: true, describedby: error_id) if @error
      root_attributes(own)
    end

    def option_class = [ OPTION, SIZES.fetch(@size) ]

    def checked?(value) = !@selected.nil? && @selected.to_s == value.to_s
  end
end
