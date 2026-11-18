# A card of link rows, the home's list: what needs attention, where to continue, what changed since
# the last visit, whom to write to. Each row opens one destination (the whole row is the target); it
# leads with a tone dot, an icon or an avatar, then the title, a caption and, at the end, a time or
# the action's words. 56 px rows below `sm`, 48 px from there.
class Home::Rows < Ui::Base
  ROOT = "overflow-hidden rounded-ui-lg border border-ui-border bg-ui-surface font-ui"

  renders_many :rows, Row

  def initialize(label: nil, **html)
    super(**html)
    @label = label
  end

  def render? = rows.any?
end
