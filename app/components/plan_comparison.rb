# The two plans in one table (D14): what fits in an environment and what both plans have; below
# `sm` the same facts come as one block per plan plus one for what both have. The
# ceilings are the ones the tenant models enforce, and the standard plan has none
# (Platform::Organization.limited_for?). `current:` marks the user's plan; with `create_path:`
# (no environment yet) the test plan carries the button that starts one. No usage is read here.
class PlanComparison < Ui::Base
  PLANS = Platform::Organization::PLANS
  CEILINGS = {
    projects: Organizations::Project::PLAN_LIMIT,
    models: Organizations::Model::PLAN_LIMIT,
    users: Organizations::User::PLAN_LIMIT
  }.freeze
  FEATURES = %i[ address api access ].freeze
  ROOT = "overflow-x-auto rounded-ui-lg border border-ui-border bg-ui-surface font-ui text-ui-text"
  CELL = "px-3 py-2.5 text-left align-middle sm:px-4"
  ROW = "border-b border-ui-border"
  CARD = "overflow-hidden rounded-ui-lg border border-ui-border bg-ui-surface"
  CARD_HEAD = "flex items-start justify-between gap-3 p-4"
  CARD_ROW = "flex items-center justify-between gap-3 border-t border-ui-border px-4 py-2.5"
  KICKER = "whitespace-nowrap px-3 pt-5 pb-2 text-left sm:px-4 font-ui-mono text-ui-kicker font-normal uppercase tracking-[0.06em] text-ui-text-3"

  def initialize(current: nil, create_path: nil, **html)
    super(**html)
    @current = choice!(:current, current, [ nil, *PLANS ])
    @create_path = create_path.presence
  end

  private

  def current?(plan) = plan == @current

  def limited?(plan) = plan != Platform::Organization::STANDARD

  def column_classes(plan) = class_names(CELL, "bg-ui-accent-soft" => current?(plan))

  def ceiling(plan, key) = limited?(plan) ? helpers.number_with_delimiter(CEILINGS.fetch(key)) : t("plan_comparison.unlimited")

  # A group heading is a row of its own; the current plan's tint runs through it, so the column has no gaps.
  def group_cells = PLANS.map { |plan| tag.td(class: column_classes(plan)) }

  def request? = @current != Platform::Organization::STANDARD
end
