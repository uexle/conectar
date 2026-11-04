# A chronological reading list: one card per day, no table headings or editable cells.
# Rows are already presented by the caller, so this also serves sent-mail logs.
class ActivityFeed < ViewComponent::Base
  ROW = "relative flex min-h-12 items-center gap-3 border-t border-ui-border px-3 py-2 first:border-t-0 hover:bg-ui-muted aria-[current=true]:bg-ui-accent-soft"
  OPEN = "min-w-0 flex-1 break-words text-ui-cell text-ui-text no-underline outline-none after:absolute after:inset-0 after:content-[''] focus-visible:after:outline-2 focus-visible:after:-outline-offset-2 focus-visible:after:outline-ui-accent"

  def initialize(rows:, current: nil, state: :ready, retry_url: nil)
    @rows = rows
    @current = current&.to_s
    @state = state
    @retry_url = retry_url
  end

  private

  def days = @rows.group_by { |row| row.fetch(:at).in_time_zone.to_date }

  def day_label(day)
    date = l(day)
    if day == Date.current
      t("activity.today", date:)
    elsif day == Date.yesterday
      t("activity.yesterday", date:)
    else
      date
    end
  end
end
