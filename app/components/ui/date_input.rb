module Ui
  # Text in the locale's date format (`18/10/2026`) plus a hidden field with the ISO date. Same pair
  # as Ui::NumberInput; ui--date-input masks the digits and keeps the hidden one in sync.
  class DateInput < Control
    ISO = /\A\d{4}-\d{2}-\d{2}\z/
    FORMAT = /\A%[dmY]([^%\w])%[dmY]\1%[dmY]\z/

    def initialize(size: :md, **args)
      super(**args)
      @size = choice!(:size, size, SIZES.keys)
      @format = I18n.t("date.formats.default")
      raise ArgumentError, "#{self.class.name} cannot use the date format #{@format.inspect}" unless @format.match?(FORMAT) && @format.scan(/%./).sort == %w[%Y %d %m]

      @date = parse(field_value)
    end

    private

    def parse(value)
      case value
      when nil, "" then nil
      when Date, Time then value.to_date
      when ISO then Date.iso8601(value)
      else raise ArgumentError, "#{self.class.name} value: #{value.inspect} is not a Date or an ISO string"
      end
    rescue Date::Error
      raise ArgumentError, "#{self.class.name} value: #{value.inspect} is not a real date"
    end

    def wrapper_attributes
      { data: { controller: "ui--date-input", "ui--date-input-format-value": @format, "ui--date-input-invalid-value": I18n.t("ui.date_input.invalid") } }
    end

    def visible_attributes
      root_attributes(
        type: :text, id: field_id, value: @date&.strftime(@format), inputmode: :numeric, maxlength: Date.new(2000, 1, 1).strftime(@format).length,
        placeholder: @html[:placeholder] || I18n.t("ui.date_input.placeholder"), disabled: disabled_attribute,
        data: { "ui--date-input-target": "visible", action: "input->ui--date-input#input" },
        class: [ SURFACE, SIZES.fetch(@size), "tabular-nums" ]
      )
    end
  end
end
