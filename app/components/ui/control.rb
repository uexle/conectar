module Ui
  # Base of the form controls (Input, Select, NumberInput...). Two modes for name, id and value:
  # with a form (`form:` a FormBuilder plus `attribute:`) they come from the builder and its
  # object, like the Rails helpers; without one, `name:` is required and the id comes from it.
  # Neither mode wraps the control in `div.field_with_errors`.
  class Control < Base
    SIZES = { sm: "h-7", md: "h-8 #{TOUCH_TARGET}", lg: "h-10 #{TOUCH_TARGET}" }.freeze
    # The visual of `.field input` in docs/reference/preview.html. `aria-invalid` turns the outline danger.
    SURFACE = "w-full rounded-ui-md border border-ui-border-strong bg-ui-surface px-2.5 font-ui text-ui-body text-ui-text " \
              "placeholder:text-ui-text-3 transition-colors duration-[120ms] ease-ui aria-invalid:border-ui-danger " \
              "disabled:cursor-not-allowed disabled:text-ui-text-3 #{FOCUS_RING}"

    # The id a control gets for the given mode; Ui::Field uses it to link label, hint and error.
    def self.resolve_id(form:, attribute:, name:, id:)
      return id.to_s if id.present?
      return form.field_id(attribute) if form && attribute

      name.to_s.gsub(/\]\[|[^-a-zA-Z0-9:.]/, "_").delete_suffix("_")
    end

    def initialize(form: nil, attribute: nil, name: nil, id: nil, value: nil, disabled: false, **html)
      super(**html)
      raise ArgumentError, "#{self.class.name} needs form: and attribute:, or name:" unless (form && attribute) || name.present?

      @form = form
      @attribute = attribute
      @name = name
      @id = id
      @value = value
      @disabled = disabled
    end

    private

    def field_name = @form && @attribute ? @form.field_name(@attribute) : @name.to_s

    def field_id = self.class.resolve_id(form: @form, attribute: @attribute, name: @name, id: @id)

    def field_value = @form && @attribute ? @form.object&.public_send(@attribute) : @value

    def disabled_attribute = @disabled ? true : nil
  end
end
