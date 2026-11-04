# P4/P5 projects: three table tags and the rest by name, beside the standard detail frame.
class ProjectCards < ViewComponent::Base
  def initialize(items:, current: nil, selected: nil, query: {})
    @items, @current, @selected, @query = items, current, selected, query
  end
end
