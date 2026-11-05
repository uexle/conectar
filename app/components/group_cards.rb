# P4/P5 groups: name, a system lock, a stack of members and two role tags, beside the detail frame.
class GroupCards < ViewComponent::Base
  TAGS = 2

  def initialize(items:, current: nil)
    @items, @current = items, current
  end

  private

  def current?(group) = group[:id] == @current

  def shown_roles(names) = names.first(TAGS)

  def more_roles(names) = names.drop(TAGS)
end
