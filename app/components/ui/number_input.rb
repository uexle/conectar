module Ui
  # Text in the locale's number format (`1.240,5`, `R$ 1.240,00`) for people, plus a hidden field with
  # the canonical value (`1240.5`) for the server. The visible input has the id and no name; the hidden
  # one has the name. The server renders both filled; ui--number-input keeps the hidden one in sync.
  class NumberInput < Control
    FORMATS = %i[decimal currency].freeze

    def initialize(format: :decimal, precision: nil, size: :md, **args)
      super(**args)
      @format = choice!(:format, format, FORMATS)
      @precision = precision || (2 if @format == :currency)
      @size = choice!(:size, size, SIZES.keys)
      @number = parse(field_value)
    end

    private

    def parse(value)
      return if value.blank?

      BigDecimal(value.to_s)
    rescue ArgumentError
      raise ArgumentError, "#{self.class.name} value: #{value.inspect} is not a number"
    end

    # "1240.5", never scientific notation; "1240.50" when a precision is set.
    def canonical
      return "" unless @number
      return helpers.number_with_precision(@number, precision: @precision, delimiter: "", separator: ".") if @precision

      @number.to_s("F").delete_suffix(".0")
    end

    def visible
      return "" unless @number
      return helpers.number_to_currency(@number, precision: @precision) if @format == :currency
      return helpers.number_with_precision(@number, precision: @precision, delimiter: I18n.t("number.format.delimiter")) if @precision

      helpers.number_with_delimiter(canonical)
    end

    def wrapper_attributes
      currency = I18n.t("number.currency.format", default: {})
      values = { decimal: I18n.t("number.format.separator"), delimiter: I18n.t("number.format.delimiter"), format: @format,
                 precision: @precision, unit: currency[:unit], "unit-format": currency[:format],
                 invalid: I18n.t("ui.number_input.invalid") }.compact
      { data: { controller: "ui--number-input" }.merge(values.transform_keys { |key| :"ui--number-input-#{key}-value" }) }
    end

    def visible_attributes
      root_attributes(
        type: :text, id: field_id, value: visible, inputmode: :decimal, disabled: disabled_attribute,
        data: { "ui--number-input-target": "visible", action: "input->ui--number-input#input blur->ui--number-input#blur focus->ui--number-input#focus" },
        class: [ SURFACE, SIZES.fetch(@size), "text-right tabular-nums" ]
      )
    end
  end
end
