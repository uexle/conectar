module Ui
  # Pick one or many values by typing: from `options:` filtered in the browser, or from `src:`, a URL
  # that answers with HTML options (see Combobox::Option). The visible input has the id and no name;
  # hidden inputs carry the name and the chosen values. ui--combobox keeps them in sync; without
  # JS the hidden inputs keep their initial values.
  class Combobox < Control
    STATES = %i[idle loading empty error].freeze
    BOX = "flex w-full flex-wrap items-center gap-1 rounded-ui-md border border-ui-border-strong bg-ui-surface px-2 font-ui " \
          "transition-colors duration-[120ms] ease-ui has-aria-invalid:border-ui-danger has-disabled:cursor-not-allowed " \
          "has-focus-visible:outline-2 has-focus-visible:outline-offset-2 has-focus-visible:outline-ui-accent"
    BOX_SIZES = { sm: "min-h-7 py-0.5", md: "min-h-8 py-[3px]", lg: "min-h-10 py-[7px]" }.freeze
    INPUT = "h-[22px] min-w-0 flex-1 bg-transparent text-ui-body text-ui-text outline-hidden placeholder:text-ui-text-3 disabled:text-ui-text-3"
    POPUP = "absolute inset-x-0 top-full z-10 mt-1 rounded-ui-lg border border-ui-border bg-ui-surface p-1 shadow-ui-1 " \
            "transition-opacity duration-[160ms] ease-ui starting:opacity-0"

    # `state:` and `open:` are the initial state of the client, so the catalog (and a reviewer) can see
    # the states that otherwise only exist while the browser works.
    def initialize(src: nil, options: nil, selected: [], multiple: false, size: :md, state: :idle, open: false, **args)
      super(**args)
      raise ArgumentError, "#{self.class.name} needs src: or options:, not both" unless src.present? ^ options.present?

      @src = src.presence
      @options = pairs!(:options, options || [])
      @multiple = multiple
      @selected = pairs!(:selected, selected)
      raise ArgumentError, "#{self.class.name} takes one selected: pair unless multiple: true" if !@multiple && @selected.size > 1

      @size = choice!(:size, size, SIZES.keys)
      @state = choice!(:state, state, STATES)
      @open = open
    end

    private

    # [[label, value], ...] with the value as a String, as it travels in the form.
    def pairs!(name, list)
      Array(list).map do |pair|
        raise ArgumentError, "#{self.class.name} #{name}: wants [label, value] pairs, got #{pair.inspect}" unless pair.is_a?(Array) && pair.size == 2 && pair.first.present?

        [ pair.first.to_s, pair.last.to_s ]
      end
    end

    def values_name
      return @form.field_name(@attribute, multiple: true) if @multiple && @form && @attribute
      return field_name.delete_suffix("[]") + "[]" if @multiple

      field_name
    end

    def listbox_id = "#{field_id}-listbox"

    def selected_values = @selected.map(&:last)

    def single_label = @selected.first&.first.to_s

    def wrapper_attributes
      count = I18n.t("ui.combobox.count")
      values = { src: @src, multiple: @multiple, state: @state, open: (true if @open),
                 empty: t("ui.combobox.empty"), loading: t("ui.combobox.loading"), error: t("ui.combobox.error"),
                 remove: t("ui.combobox.remove", name: "%{name}"), "count-one": count[:one], "count-other": count[:other] }.compact
      { class: "relative font-ui", data: { controller: "ui--combobox", action: "focusout->ui--combobox#leave click@window->ui--combobox#outside" }.merge(values.transform_keys { |key| :"ui--combobox-#{key}-value" }) }
    end

    def input_attributes
      root_attributes(
        type: :text, id: field_id, value: (single_label unless @multiple), role: "combobox", autocomplete: "off", disabled: disabled_attribute,
        aria: { autocomplete: "list", expanded: false, controls: listbox_id, haspopup: "listbox" },
        data: { "ui--combobox-target": "input",
                action: "focus->ui--combobox#open click->ui--combobox#open input->ui--combobox#search keydown->ui--combobox#keydown" },
        class: INPUT
      )
    end

    def chip_for(label, value)
      remove = { label: t("ui.combobox.remove", name: label), data: remove_data(value) } unless @disabled
      render(Chip.new(remove: remove, disabled: @disabled, data: { "ui--combobox-target": "chip", value: value })) { label }
    end

    def remove_data(value) = { action: "click->ui--combobox#remove", "ui--combobox-value-param": value }

    # The controller clones this and fills in the label, the remove label and the value.
    def chip_template
      tag.template(data: { "ui--combobox-target": "chipTemplate" }) do
        render(Chip.new(remove: { label: "…", data: remove_data("") }, data: { "ui--combobox-target": "chip" })) { "…" }
      end
    end

    # The list is named like the combobox: by the aria label the caller gave, else by the Field label.
    def listbox_aria
      aria = @html[:aria] || {}
      return { label: aria[:label] } if aria[:label]

      { labelledby: aria[:labelledby] || "#{field_id}-label" }
    end

    def option_for(label, value, index)
      render(Option.new(label: label, value: value, id: "#{listbox_id}-option-#{index}", selected: selected_values.include?(value)))
    end

    # In multiple mode a chosen option leaves the list, as the server leaves it out of `src:` answers.
    def listed_options
      @options.reject { |_, value| @multiple && selected_values.include?(value) }
    end
  end
end
