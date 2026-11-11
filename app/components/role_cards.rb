# The roles as separate cards, up to three columns, as GroupCards: the name (a link that opens the
# role's sheet beside the list) with a keyhole on the protected ones, one sentence of what the role
# does, up to two groups as tags and "+N" for the rest, and the people it reaches as an AvatarStack.
# `items`: [ { id:, name:, url:, protected:, summary:, groups: [ names ], hidden_groups: n, people: [ { name: } ] } ].
class RoleCards < ViewComponent::Base
  TAGS = 2
  PEOPLE = 3

  def initialize(items:, current: nil)
    @items, @current = items, current
  end

  private

  def current?(role) = role[:id] == @current

  def shown_groups(role) = role[:groups].first(TAGS)

  # The groups beyond the tags the actor reads, and the ones it does not read.
  def extra_groups(role) = role[:groups].drop(TAGS)

  def extra_count(role) = extra_groups(role).size + role[:hidden_groups]

  def extra_label(role)
    names = extra_groups(role)
    return t("roles.cards.more_groups", count: extra_count(role)) if names.size < extra_count(role)

    t("roles.cards.more_named", count: names.size, names: names.to_sentence)
  end
end
