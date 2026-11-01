# What someone can do, in sentences (D3): one card per reach (the environment, each project) with
# the groups that grant it, from an Authorization::AccessSummary. Empty, one line says so.
class AccessSummary < ViewComponent::Base
  def initialize(summary:, empty: nil)
    @summary = summary
    @empty = empty
  end

  private

  def via(block)
    names = block.via + (block.hidden.positive? ? [ t("access_summary.other_groups", count: block.hidden) ] : [])
    t("access_summary.via", groups: names.to_sentence) if names.any?
  end
end
