# P4/P5 projects: a hairline card per project, as RoleCards, with up to three tables as tags, beside the standard detail frame.
class ProjectCards < ViewComponent::Base
  NAMED = 3

  def initialize(items:, current: nil, selected: nil, query: {})
    @items, @current, @selected, @query = items, current, selected, query
  end

  private

  def shown_tables(tables) = tables.first(NAMED)

  def more_tables(tables) = tables.drop(NAMED)
end
