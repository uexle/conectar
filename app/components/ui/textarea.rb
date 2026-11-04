module Ui
  class Textarea < Control
    def initialize(rows: 3, **args)
      super(**args)
      @rows = rows
    end

    def call
      tag.textarea(field_value, **root_attributes(
        name: field_name, id: field_id, rows: @rows, disabled: disabled_attribute,
        class: [ SURFACE, "resize-y py-1.5" ]
      ))
    end
  end
end
