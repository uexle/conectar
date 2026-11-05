# What someone can do, in sentences (D3): one card per reach (the environment, each project) with
# the groups that grant it, from an Authorization::AccessSummary. Empty, one line says so.
class AccessSummary < ViewComponent::Base
  # `outside:` names the projects the summary has no block for; with at least one block, one line says
  # there is no access in them.
  def initialize(summary:, empty: nil, outside: [])
    @summary = summary
    @empty = empty
    @outside = outside
  end

  private

  def via(block)
    names = block.via + (block.hidden.positive? ? [ t("access_summary.other_groups", count: block.hidden) ] : [])
    t("access_summary.via", groups: names.to_sentence) if names.any?
  end
end
