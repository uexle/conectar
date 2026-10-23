module Ui
  class Select < Control
    def initialize(options: nil, selected: nil, include_blank: false, size: :md, **args)
      super(value: selected, **args)
      raise ArgumentError, "#{self.class.name} needs options:" if options.blank?

      @options = options
      @include_blank = include_blank
      @size = choice!(:size, size, SIZES.keys)
    end

    def call
      tag.select(**root_attributes(
        name: field_name, id: field_id, disabled: disabled_attribute, class: [ SURFACE, SIZES.fetch(@size) ]
      )) do
        blank = @include_blank ? tag.option(@include_blank == true ? "" : @include_blank, value: "") : "".html_safe
        safe_join([ blank, options_for_select(@options, field_value) ])
      end
    end
  end
end
