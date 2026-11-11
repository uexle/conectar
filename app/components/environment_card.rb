# The ready environment at Início. `:welcome` is the just-created one (address to copy, Open, how to
# sign in and the next steps); `:compact` is the shortcut it shrinks to after a few visits or days
# (Platform::Organization#welcoming?). Both start from EnvironmentIdentity.
class EnvironmentCard < Ui::Base
  VARIANTS = %i[ welcome compact ].freeze
  NEXT_STEPS = { table: "table", team: "users-three" }.freeze
  BLOCK = "flex flex-col gap-4 p-4 sm:p-6"
  TEXT = "text-ui-cell text-ui-text-2"
  KICKER = "font-ui-mono text-ui-kicker uppercase tracking-[0.06em] text-ui-text-3"
  STEP_ICON = "inline-flex size-8 shrink-0 items-center justify-center rounded-ui-md bg-ui-muted text-ui-text"

  def initialize(organization:, origin:, open_href: origin, variant: :welcome, **html)
    super(**html)
    raise ArgumentError, "#{self.class.name} needs a ready organization" unless organization&.success?

    @organization = organization
    @origin = origin
    @open_href = open_href
    @variant = choice!(:variant, variant, VARIANTS)
  end

  private

  def welcome? = @variant == :welcome

  def plan_name = t("layouts.chrome.plans.#{@organization.plan}")

  def root = root_attributes(id: "environment-card", data: { variant: @variant }, class: "flex flex-col gap-3 font-ui")
end
