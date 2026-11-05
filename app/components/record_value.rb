# A catalog field shown on a record page or in the panel beside the grid.
class RecordValue < ViewComponent::Base
  CELLS = DataGrid::Column::CELLS.except("relation", "file")

  def initialize(record:, rule:, relations:, query: {})
    @record = record
    @rule = rule
    @relations = relations
    @query = query
  end

  def call
    rule = @rule
    case rule[:kind]
    when "relation" then relation_value(rule)
    when "file" then file_value(rule)
    when *CELLS.keys then cell_value(rule)
    else text_value(rule)
    end || empty
  end

  private

  def empty = tag.span("—", class: "text-ui-text-3")

  def text_value(rule)
    raw = @record.public_send(rule[:column])
    kind = Organizations::AttributeKind.fetch(rule[:kind])
    tag.span(kind.format(raw).to_s, class: "whitespace-pre-line wrap-anywhere") unless kind.empty_value?(raw)
  end

  def cell_value(rule)
    column = DataGrid::Column.new(key: rule[:column], label: "", icon: "", cell: CELLS.fetch(rule[:kind]), rule:)
    html = render(column.cell(@record))
    html.presence
  end

  # A chip with the display field; a link to the related record when the person may read it.
  def relation_value(rule)
    related = @relations.related(rule)
    return unless related

    text = related.respond_to?(:display_label) ? related.display_label : related.name
    href = @relations.related_path(rule, related, query: @query)
    render(Ui::Chip.new(href:, data: ({ turbo_frame: "_top" } if href))) { text }
  end

  def file_value(rule)
    attachment = @record.public_send(rule[:identifier])
    return unless attachment.attached?

    link_to attachment.filename.to_s, helpers.rails_blob_path(attachment, expires_in: Organizations::Model::Entry::FILE_URL_TTL),
      class: "break-all text-ui-text underline-offset-2 hover:underline #{Ui::Base::FOCUS_RING}", data: { turbo: false }
  end
end
