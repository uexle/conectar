module Ui
  # Single choice among 2 to 6 options, native radios so it submits inside a <form> without JS. With
  # `navigation: true` the options are [text, href] and it is a <nav> of links instead, the current
  # one (`selected:` its href) marked with aria-current; no name, nothing submitted. `full: true`
  # makes the options share the whole width.
  class SegmentedControl < Base
    TRACK = "inline-flex max-w-full flex-wrap gap-0.5 rounded-ui-lg border bg-ui-surface p-0.5 font-ui"
    FULL_TRACK = "flex w-full gap-0.5 rounded-ui-lg border bg-ui-surface p-0.5 font-ui"
    OPTION = "inline-flex cursor-pointer items-center rounded-ui-md px-2.5 text-ui-text-2 transition-colors duration-[120ms] ease-ui " \
             "has-checked:bg-ui-muted has-checked:font-medium has-checked:text-ui-text " \
             "has-focus-visible:outline-2 has-focus-visible:outline-offset-2 has-focus-visible:outline-ui-accent " \
             "has-disabled:cursor-not-allowed has-disabled:opacity-50"
    LINK = "inline-flex items-center rounded-ui-md px-2.5 text-ui-text-2 no-underline transition-colors duration-[120ms] ease-ui " \
           "hover:text-ui-text aria-[current=page]:bg-ui-muted aria-[current=page]:font-medium aria-[current=page]:text-ui-text #{FOCUS_RING}"
    SIZES = { sm: "h-7 text-ui-cell", md: "h-8 text-ui-body" }.freeze
    # Inside the track, a step under TOUCH_PADDING: the options already sit on the track's padding.
    MOBILE_PADDING = "max-sm:px-3"

    def initialize(label:, options:, name: nil, selected: nil, size: :sm, disabled: false, error: nil, navigation: false, full: false, **html)
      super(**html)
      raise ArgumentError, "#{self.class.name} needs a name: unless it is navigation" if name.blank? && !navigation
      raise ArgumentError, "#{self.class.name} needs 2 to 6 options" unless (2..6).cover?(options.size)
      raise ArgumentError, "#{self.class.name} needs a label" if label.blank?

      @name = name
      @label = label
      @options = options
      @selected = selected
      @size = choice!(:size, size, SIZES.keys)
      @disabled = disabled
      @navigation = navigation
      @full = full
      @error = error.presence
    end

    private

    def error_id = "#{@name.to_s.parameterize}-error"

    def track = @full ? FULL_TRACK : TRACK

    def group_attributes
      own = { role: "radiogroup", aria: { label: @label }, class: [ track, @error ? "border-ui-danger" : "border-ui-border" ] }
      own[:aria].merge!(invalid: true, describedby: error_id) if @error
      root_attributes(own)
    end

    def option_class = [ OPTION, TOUCH_TARGET, SIZES.fetch(@size), MOBILE_PADDING, ("flex-1 justify-center" if @full) ]

    def link_class = [ LINK, TOUCH_TARGET, SIZES.fetch(@size), MOBILE_PADDING, ("flex-1 justify-center" if @full) ]

    def wrapper_class = @full ? "flex w-full flex-col gap-1.5" : "flex w-fit max-w-full flex-col gap-1.5"

    def nav_attributes = root_attributes(aria: { label: @label }, class: [ track, "border-ui-border" ])

    def checked?(value) = !@selected.nil? && @selected.to_s == value.to_s
  end
end
