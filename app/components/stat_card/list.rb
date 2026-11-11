# The admin home's StatCards: one list card (hairlines between the lines) below `sm`, a grid of cards from `sm`.
class StatCard::List < ViewComponent::Base
  CLASSES = "grid grid-cols-1 divide-y divide-ui-border overflow-hidden rounded-ui-lg border border-ui-border bg-ui-surface " \
            "sm:gap-3 sm:divide-y-0 sm:overflow-visible sm:rounded-none sm:border-0 sm:bg-transparent md:grid-cols-2 lg:grid-cols-4"

  def initialize(label:)
    @label = label
  end

  def call = tag.nav(content, class: CLASSES, aria: { label: @label })
end
