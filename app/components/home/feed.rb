# A short feed of what happened, newest first, for a home: when (today 09:42, yesterday 18:12 or the
# date), who (avatar), the sentence, the outcome when it is not a success, and the source. Each row
# opens the event in the Activity. `rows:` [ { at:, text:, href:, actor:, source:, tone:, outcome: } ]
# (`actor` a person's name, nil for the system; `outcome` nil when the event succeeded).
class Home::Feed < Ui::Base
  ROOT = "overflow-hidden rounded-ui-lg border border-ui-border bg-ui-surface font-ui"
  ROW = "relative flex min-h-14 items-center gap-3 border-t border-ui-border px-4 py-2 first:border-t-0 hover:bg-ui-muted sm:min-h-12"
  OPEN = "min-w-0 flex-1 break-words text-ui-cell text-ui-text no-underline outline-none after:absolute after:inset-0 after:content-[''] " \
         "focus-visible:after:outline-2 focus-visible:after:-outline-offset-2 focus-visible:after:outline-ui-accent"

  def initialize(rows:, label: nil, **html)
    super(**html)
    @rows = rows
    @label = label
  end

  def render? = @rows.any?

  private

  def when_label(at)
    at = at.in_time_zone
    time = l(at, format: "%H:%M")
    if at.to_date == Date.current then t("home_blocks.feed.today", time:)
    elsif at.to_date == Date.yesterday then t("home_blocks.feed.yesterday", time:)
    else l(at.to_date)
    end
  end
end
