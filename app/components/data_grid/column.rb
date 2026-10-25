# One column of a DataGrid: what the header shows (label, type icon), how the cell draws the value
# and whether the column sorts. `for_entry` describes the columns of a model's records from the
# rules of its catalog (the listing catalog keeps only the query).
class DataGrid::Column
  ICONS = {
    "text" => "text-aa", "integer" => "number-square-one", "decimal" => "number-square-one",
    "boolean" => "toggle-left", "date" => "calendar-blank", "datetime" => "clock",
    "enumeration" => "list-bullets", "file" => "paperclip", "relation" => "arrow-up-right"
  }.freeze
  CELLS = {
    "integer" => "Cell::Number", "decimal" => "Cell::Number", "boolean" => "Cell::Boolean",
    "date" => "Cell::Date", "datetime" => "Cell::Date", "enumeration" => "Cell::Enumeration",
    "file" => "Cell::File", "relation" => "Cell::Relation"
  }.freeze

  # The kinds edited in the cell itself; the others are edited in the record panel.
  INLINE = %w[ text integer decimal boolean enumeration ].freeze

  attr_reader :key, :label, :icon, :rule, :counts

  # key: the sort param (the column of the table); rule: the catalog rule (nil for the id);
  # counts: { record id => count } for an N:N column; editable: the record's form edits the value.
  def initialize(key:, label:, icon:, cell:, rule: nil, sortable: false, counts: nil, editable: false)
    @key = key
    @label = label
    @icon = icon
    @cell = cell
    @rule = rule
    @sortable = sortable
    @counts = counts
    @editable = editable
  end

  # Order: id, the attributes in the model's order (files last), N:N links, then the owner.
  def self.for_entry(entry_class, records:, actor:)
    labels = entry_class.attribute_labels
    edited = entry_class.editable_attribute_names
    sorts = entry_class.listing_catalog.sorts
    columns = [ new(key: "id", label: I18n.t("data_grid.id"), icon: "hash", cell: "Cell::Id", sortable: sorts.include?("id")) ]
    entry_class.catalog_rules.each do |rule|
      columns << new(
        key: rule[:column], label: labels[rule[:column]] || labels[rule[:identifier]], rule:,
        icon: ICONS.fetch(rule[:kind]), cell: CELLS.fetch(rule[:kind], "Cell::Text"), sortable: sorts.include?(rule[:column]),
        editable: [ rule[:column], rule[:identifier] ].any? { |name| edited.include?(name.to_s) }
      )
    end
    entry_class.link_rules.each do |rule|
      counts = entry_class.link_counts_for(records, rule, actor:)
      columns << new(key: rule[:identifier], label: labels[rule[:identifier]], icon: "arrows-left-right", cell: "Cell::Links", rule:, counts:, editable: true)
    end
    if entry_class.reflect_on_association(:owned_by)
      rule = { kind: "relation", identifier: "owned_by", column: "owned_by_id" }
      columns << new(key: "owned_by", label: labels["owned_by"], icon: "user", cell: "Cell::Relation", rule:)
    end
    columns
  end

  def sortable? = @sortable
  def editable? = @editable
  def inline? = @editable && INLINE.include?(@rule&.dig(:kind))
  def numeric? = [ "Cell::Number", "Cell::Links" ].include?(@cell)
  def cell(record) = @cell.constantize.new(record:, column: self)
end
