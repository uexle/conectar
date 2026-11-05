class GroupCards < ViewComponent::Base
  TAGS = 2
  NAMED = 3

  def initialize(items:, current: nil)
    @items, @current = items, current
  end

  private

  def current?(group) = group[:id] == @current

  def members_text(members)
    return t("groups.cards.nobody") if members.empty?
    return t("groups.cards.people", count: members.size) if members.size > NAMED

    members.map { |member| member[:first_name] }.to_sentence
  end

  def shown_roles(names) = names.first(TAGS)

  def more_roles(names) = names.drop(TAGS)
end
