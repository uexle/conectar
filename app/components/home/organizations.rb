# The admin's registry rows, with phase progress for the live queue and owner/plan for recent rows.
class Home::Organizations < Ui::Base
  ROOT = "overflow-hidden rounded-ui-lg border border-ui-border bg-ui-surface font-ui"
  ROW = "relative flex min-h-16 flex-wrap items-center gap-3 border-t border-ui-border px-4 py-3 first:border-t-0 hover:bg-ui-muted sm:flex-nowrap"
  OPEN = "text-ui-body font-medium text-ui-text no-underline outline-none after:absolute after:inset-0 after:content-[''] focus-visible:after:outline-2 focus-visible:after:-outline-offset-2 focus-visible:after:outline-ui-accent"
  RECENT = "relative grid min-h-16 grid-cols-[minmax(0,1fr)_auto] items-center gap-2 border-t border-ui-border px-4 py-3 first:border-t-0 hover:bg-ui-muted lg:grid-cols-[minmax(0,1.5fr)_minmax(0,1.3fr)_5rem_7rem_6rem] lg:gap-4"
  TEXT = "break-words text-ui-cell text-ui-text-2"
  CAPTION = "break-all font-ui-mono text-ui-caption text-ui-text-3"
  PROGRESS = "h-1 w-full appearance-none overflow-hidden rounded-full bg-ui-muted [&::-webkit-progress-bar]:bg-ui-muted [&::-webkit-progress-value]:bg-ui-accent [&::-moz-progress-bar]:bg-ui-accent"

  def initialize(organizations:, provisioning: false, **html)
    super(**html)
    @organizations, @provisioning = organizations, provisioning
  end

  private

  def tone(organization)
    return :danger if organization.errored?
    return :success if organization.success?

    organization.processing? ? :accent : :neutral
  end
end
