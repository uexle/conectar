# The plan's use on a home: on a plan with a ceiling, one bar per row (warning from 80 %), the same
# numbers as Settings → Environment; on a plan without one, only the counts. `rows:` the rows of
# Organizations::PlanUsage (or anything with key, count, limit and near?).
class Home::Usage < Ui::Base
  def initialize(rows:, limited:, **html)
    super(**html)
    @rows = rows
    @limited = limited
  end

  private

  def label(row) = t("home_blocks.usage.#{row.key}")
end
