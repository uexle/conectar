class RecordChoiceList < ViewComponent::Base
  def initialize(choices:, project:, target:)
    @choices = choices
    @project = project
    @target = target
  end

  private

  def label(row)
    row.respond_to?(:id) ? helpers.record_label(row) : row.fetch(:label)
  end

  def path(row)
    return row.fetch(:path) unless row.respond_to?(:id)

    helpers.tenant_record_path(@project, @target.identifier, row)
  end
end
