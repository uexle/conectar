# The fields of a record's form, generated from the catalog of its model and grouped by kind:
# Fields (values and N:1/1:1 relations, in the model's order), Files and Relations (N:N). Each
# field is a Ui::Field with the control of its kind and the error of the last submit beside it.
# Every applied attribute and N:N is a field: what the form shows is what Tenant::RecordsController
# writes. The caller owns the <form>; `relations:` (RecordPanel::Relations) gives the related records,
# the URL a relation's combobox searches and the N:N; `autofocus:` puts the focus on the first field;
# `columns: 2` (the record's own page) puts Fields and Files in two columns from lg.
class RecordForm < ViewComponent::Base
  # An N:N combobox sends the ids chosen and the ids it showed; the controller adds and removes the
  # difference (Tenant::RecordsController#link_changes).
  LINKS = "record_links"
  LINKS_SHOWN = "record_links_shown"

  def initialize(form:, record:, relations:, autofocus: false, columns: 1)
    @form = form
    @record = record
    @relations = relations
    @autofocus = autofocus
    @columns = columns
  end

  private

  # In the model's order, as the grid's columns.
  def rules = @record.class.catalog_rules

  def fields = rules.reject { |rule| rule[:kind] == "file" }

  def files = rules.select { |rule| rule[:kind] == "file" }

  def links
    @links ||= @relations.pickers
  end

  def groups
    [ [ :fields, fields ], [ :files, files ], [ :links, links ] ].reject { |_, items| items.empty? }
  end

  def base_errors = @record.errors[:base]

  # The N:N stay on their own line: each combobox lists its chips.
  def group_class(name) = class_names("grid min-w-0 gap-4", "lg:grid-cols-2 lg:gap-x-6" => @columns == 2 && name != :links)

  def label(rule) = @record.class.human_attribute_name(rule[:column])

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
    when "relation" then field.with_combobox(src: @relations.choices_url(rule), selected: related(rule), **focus)
    when "file" then field.with_file_drop(**focus)
    else field.with_input(**focus)
    end
  end

  def checkbox(rule)
    render(Ui::Checkbox.new(label: label(rule), error: error(rule), form: @form, attribute: rule[:column], stacked: true, autofocus: (true if autofocus!)))
  end

  def datetime_value(rule)
    value = @record.public_send(rule[:column])
    value.respond_to?(:strftime) ? value.strftime("%Y-%m-%dT%H:%M") : value
  end

  def related(rule)
    record = @relations.related(rule)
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
