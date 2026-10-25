# The fields of a record's form, generated from the catalog of its model and grouped by kind:
# Fields (values and N:1/1:1 relations, in the model's order), Files and Relations (N:N). Each
# field is a Ui::Field with the control of its kind and the error of the last submit beside it.
# The caller owns the <form>; `choices_url` maps (rule, record) to the URL a relation's combobox
# searches; `autofocus:` puts the focus on the first field.
class RecordForm < ViewComponent::Base
  # An N:N combobox sends the ids chosen and the ids it showed; the controller adds and removes the
  # difference (Tenant::RecordsController#link_changes).
  LINKS = "record_links"
  LINKS_SHOWN = "record_links_shown"

  def initialize(form:, formable:, choices_url:, autofocus: false)
    @form = form
    @formable = formable
    @choices_url = choices_url
    @record = formable.record
    @autofocus = autofocus
  end

  private

  # In the model's order, as the grid's columns.
  def rules
    @rules ||= @record.class.catalog_rules.select do |rule|
      [ rule[:column], rule[:identifier] ].any? { |name| @formable.field_names.include?(name) && @formable.editable?(name) }
    end
  end

  def fields = rules.reject { |rule| rule[:kind] == "file" }

  def files = rules.select { |rule| rule[:kind] == "file" }

  def links
    @links ||= helpers.record_n_to_n_pickers(@formable)
  end

  def groups
    [ [ :fields, fields ], [ :files, files ], [ :links, links ] ].reject { |_, items| items.empty? }
  end

  def base_errors = @record.errors[:base]

  def label(rule) = helpers.formable_label(@record, rule[:column])

  def error(rule) = (@record.errors[rule[:column]] + @record.errors[rule[:identifier]]).first

  def required?(rule) = rule[:required] && Organizations::AttributeKind.fetch(rule[:kind]).presence_checked?

  # Only the first control of the form takes the focus.
  def autofocus!
    return false unless @autofocus

    @autofocus = false
    true
  end

  def field(rule, &)
    render(Ui::Field.new(label: label(rule), error: error(rule), required: required?(rule), form: @form, attribute: rule[:column]), &)
  end

  def control(field, rule)
    focus = { autofocus: (true if autofocus!) }.compact
    case rule[:kind]
    when "integer", "decimal" then field.with_number_input(**focus)
    when "date" then field.with_date_input(**focus)
    when "datetime" then field.with_input(type: :"datetime-local", value: datetime_value(rule), **focus)
    when "enumeration" then field.with_select(options: rule[:enum_values], include_blank: true, **focus)
    when "relation" then field.with_combobox(src: @choices_url.call(rule, @record), selected: related(rule), **focus)
    when "file" then field.with_file_drop(**focus)
    else field.with_input(**focus)
    end
  end

  def checkbox(rule)
    render(Ui::Checkbox.new(label: label(rule), error: error(rule), form: @form, attribute: rule[:column], autofocus: (true if autofocus!)))
  end

  def datetime_value(rule)
    value = @record.public_send(rule[:column])
    value.respond_to?(:strftime) ? value.strftime("%Y-%m-%dT%H:%M") : value
  end

  def related(rule)
    record = helpers.record_related(@record, rule)
    record ? [ [ helpers.record_label(record), record.id ] ] : []
  end

  def link_field(picker)
    ident = picker[:rule][:identifier]
    selected = picker[:items].map { |item| [ item[:label], item[:id] ] }
    render(Ui::Field.new(label: picker[:title], name: "#{LINKS}[#{ident}]")) do |field|
      field.with_combobox(src: picker[:pick_url], multiple: true, selected:, autofocus: (true if autofocus!))
    end
  end

  def link_shown(picker)
    name = "#{LINKS_SHOWN}[#{picker[:rule][:identifier]}][]"
    safe_join(picker[:items].map { |item| hidden_field_tag(name, item[:id], id: nil) })
  end
end
