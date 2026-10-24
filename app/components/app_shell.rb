# The shell of the tenant in the new interface: sidebar, top bar and the page. It takes data already
# resolved by the layout (labels, paths, which item is current), so it knows nothing of hosts or
# authorization; the narrow-screen navigation is the same Sidebar inside a Ui::Drawer.
class AppShell < ViewComponent::Base
  # What the rail takes away fades out and drops from the accessibility tree at the end (visibility
  # is discrete, so it stays until the opacity is done), while everything that stays keeps its place.
  RAIL_FADE = "transition-[opacity,visibility] duration-[160ms] ease-ui motion-reduce:transition-none " \
              "group-data-[collapsed=true]/side:invisible group-data-[collapsed=true]/side:opacity-0"

  renders_one :actions

  # entries: [ { section: "Models" | nil, items: [ { key:, label:, path:, icon:, current: } ] } ]
  # trail: [ { label:, path: } ] ending in the current page; project: { name: }; projects: [ { name:, path:, current: } ]
  # account: { name:, caption:, path:, logout_path: }; records_path: where the palette asks for records (nil: it does not)
  def initialize(entries:, home_path:, trail:, account:, project: nil, projects: [], records_path: nil, collapsed: false, fill: false, wide: false)
    @entries = entries
    @home_path = home_path
    @trail = trail
    @account = account
    @project = project
    @projects = projects
    @records_path = records_path
    @collapsed = collapsed
    @fill = fill
    @wide = wide
  end

  private

  def sidebar(docked:)
    AppShell::Sidebar.new(entries: @entries, home_path: @home_path, account: @account, project: @project, projects: @projects, docked:, collapsed: @collapsed)
  end

  def main_classes = [ "min-h-0 flex-1 px-6", (@fill ? "flex flex-col overflow-hidden" : "overflow-y-auto") ]

  def page_classes = [ @fill ? "flex min-h-0 flex-1 flex-col py-6" : "py-6", ("mx-auto w-full max-w-[90rem]" unless @wide) ]
end
