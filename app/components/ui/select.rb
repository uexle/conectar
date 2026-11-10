module Ui
  class Select < Control
    # `bare: true` drops the border and the surface: a quiet select that sits in a line of text (the
    # "Which" of a role editor row on a narrow screen), 40 px tall so it is still a touch target.
    def initialize(options: nil, selected: nil, include_blank: false, size: :md, bare: false, **args)
      super(value: selected, **args)
      @bare = bare
      raise ArgumentError, "#{self.class.name} needs options:" if options.blank?

      @options = options
      @include_blank = include_blank
      @size = choice!(:size, size, SIZES.keys)
    end

    # The native arrow hugs the right border and cannot be moved, so the select drops it and a
    # caret-down icon sits 10 px from the edge, the same inset as the text on the left.
    def call
      tag.span(class: "relative block") do
        safe_join([ select_tag, helpers.icon("caret-down", class: @bare ? BARE_ICON : ICON, "aria-hidden": "true") ])
      end
    end

    private

    BARE = "h-10 w-full cursor-pointer appearance-none rounded-ui-md bg-transparent pr-6 text-right font-ui text-ui-cell text-ui-text-2 " \
           "disabled:cursor-not-allowed disabled:text-ui-text-3 #{FOCUS_RING} #{TOUCH_TARGET}"
    BARE_ICON = "pointer-events-none absolute right-0 top-1/2 size-4 -translate-y-1/2 text-ui-text-2"
    ICON = "pointer-events-none absolute right-2.5 top-1/2 size-4 -translate-y-1/2 text-ui-text-2 peer-disabled:text-ui-text-3"

    def select_tag
      tag.select(**root_attributes(
        name: field_name, id: field_id, disabled: disabled_attribute, class: @bare ? [ BARE, "peer" ] : [ SURFACE, SIZES.fetch(@size), "peer appearance-none pr-8" ]
      )) do
        blank = @include_blank ? tag.option(@include_blank == true ? "" : @include_blank, value: "") : "".html_safe
        safe_join([ blank, options_for_select(@options, field_value) ])
      end
    end
  end
end
