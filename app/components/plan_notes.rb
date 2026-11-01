# What to know about the plans, after the comparison: what happens at the ceiling and, once the
# environment is ready, where its usage shows (`usage_href:` is the environment's settings).
class PlanNotes < Ui::Base
  KICKER = "font-ui-mono text-ui-kicker font-normal uppercase tracking-[0.06em] text-ui-text-3"
  ICON = "mt-0.5 size-4 shrink-0 text-ui-text-2"

  def initialize(usage_href: nil, **html)
    super(**html)
    @usage_href = usage_href.presence
  end
end
