module Ui
  class Input < Control
    TYPES = %i[text email password search tel url datetime-local].freeze

    def initialize(type: :text, size: :md, mono: false, **args)
      super(**args)
      @type = choice!(:type, type, TYPES)
      @size = choice!(:size, size, SIZES.keys)
      @mono = mono
    end

    def call
      value = @value.nil? ? field_value : @value unless @type == :password
      tag.input(**root_attributes(
        type: @type, name: field_name, id: field_id, disabled: disabled_attribute,
        value:,
        class: [ SURFACE, SIZES.fetch(@size), @mono && "font-ui-mono text-ui-cell" ]
      ))
    end
  end
end
