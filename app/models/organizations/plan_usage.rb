# The environment's use of its plan, the same numbers in Settings → Environment and on the home:
# projects, the tables that count (published, or publishing, outside junctions) and people, each
# against the Test plan's ceiling. On Standard there is no ceiling to show, only the counts.
class Organizations::PlanUsage
  Row = Data.define(:key, :count, :limit) do
    # 80 % or more of the ceiling: the bar turns to warning and the home asks for attention.
    def near? = count * 5 >= limit * 4
  end

  def initialize(slug = Tenancy::Record.current_tenant)
    @slug = slug
  end

  def limited?
    return @limited if defined?(@limited)

    @limited = Platform::Organization.limited_for?(@slug)
  end

  def rows
    @rows ||= [
      Row.new(:projects, Organizations::Project.count, Organizations::Project::PLAN_LIMIT),
      Row.new(:tables, Organizations::Model.counted_toward_plan_limit.count, Organizations::Model::PLAN_LIMIT),
      Row.new(:people, Organizations::User.count, Organizations::User::PLAN_LIMIT)
    ]
  end

  def near_limit = limited? ? rows.select(&:near?) : []
end
