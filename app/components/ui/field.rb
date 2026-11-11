module Ui
  # Label, one control, hint and error, tied by ids. The control comes in a slot and receives the
  # form, attribute, name, id and the aria links from here, so each screen states them once.
  class Field < Base
    CONTROLS = {
      input: Input, textarea: Textarea, select: Select,
      number_input: NumberInput, date_input: DateInput, file_drop: FileDrop, combobox: Combobox
    }.freeze

    renders_one :control, types: CONTROLS.to_h { |name, klass|
      [ name, { renders: ->(**args) { klass.new(**control_arguments(args)) }, as: name } ]
    }
    # A link on the label's line, at the right ("Forgot password" beside "Password").
    renders_one :label_link, ->(**args) { Ui::Link.new(standalone: true, **args) }

    # `required:` marks the label and sets aria-required; the server still says what is missing.
    def initialize(label:, hint: nil, error: nil, required: false, form: nil, attribute: nil, name: nil, id: nil, **html)
      super(**html)
      raise ArgumentError, "#{self.class.name} needs a label" if label.blank?
      raise ArgumentError, "#{self.class.name} needs form: and attribute:, or name:" unless (form && attribute) || name.present?

      @label = label
      @hint = hint.presence
      @required = required
      @form = form
      @attribute = attribute
      @name = name
      @id = Control.resolve_id(form:, attribute:, name:, id:)
      @error = error.presence || model_error
    end

    def before_render
      raise ArgumentError, "#{self.class.name} needs a control slot (with_input, with_select...)" unless control?
    end

    private

    def hint_id = "#{@id}-hint"

    def error_id = "#{@id}-error"

    def model_error
      object = @form&.object
      object.errors[@attribute].first if @attribute && object.respond_to?(:errors)
    end

    def control_arguments(args)
      describedby = [ (hint_id if @hint), (error_id if @error) ].compact.join(" ")
      aria = { describedby: describedby.presence, invalid: (true if @error), required: (true if @required) }.compact
      args.merge(form: @form, attribute: @attribute, name: @name, id: @id).merge(aria: (args[:aria] || {}).merge(aria))
    end
  end
end
