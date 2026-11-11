# A read-only table for the results of a relation tab's scoped search.
class RecordRelationTable < ViewComponent::Base
  def initialize(rows:, project:, model:, query: {}, parent_column: nil)
    @rows = rows
    @project = project
    @model = model
    @query = query.symbolize_keys
    @parent_column = parent_column
  end

  private

  def records
    @records ||= @rows.merge(@rows.klass.with_catalog_includes).to_a
  end

  def record_heading
    display_column = @rows.klass.display_rule&.dig(:column)
    @rows.klass.attribute_labels[display_column] || t("record_page.related_record")
  end

  def columns
    klass = @rows.klass
    omitted = [ "owned_by", @parent_column, klass.display_rule&.dig(:column) ]
    @columns ||= DataGrid::Column.for_entry(klass, records: [], actor: nil).reject do |column|
      column.rule.nil? || column.counts || omitted.include?(column.key)
    end
  end

  def target
    @target ||= @project.models.live.find(@rows.klass.schema_model_id)
  end

  def path(record)
    helpers.tenant_record_path(@project, target.identifier, record, **(target.id == @model.id ? @query : {}))
  end
end
