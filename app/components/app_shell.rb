# The shell of the new interface on the three hosts: sidebar, top bar (AppShell::Topbar) and the page.
# It takes data already resolved by the layout (labels, paths, which item is current), so it knows
# nothing of authorization; `host:` only picks what sits in the switcher's place. The narrow-screen
# navigation is the same Sidebar inside a Ui::Drawer.
class AppShell < ViewComponent::Base
  # What the rail takes away fades out and drops from the accessibility tree at the end (visibility
  # is discrete, so it stays until the opacity is done), while everything that stays keeps its place.
  RAIL_FADE = "transition-[opacity,visibility] duration-[160ms] ease-ui motion-reduce:transition-none " \
              "group-data-[collapsed=true]/side:invisible group-data-[collapsed=true]/side:opacity-0"

  # The page is what moves between two screens; the sidebar and the top bar have names of their own and stay.
  PAGE_TRANSITION = "[view-transition-name:shell-page]"

  # What the Topbar draws on its right, in this order; there is no generic slot (P1).
  renders_one :presence
  renders_one :modes
  renders_one :api
  renders_one :theme

  # entries: [ { section: "Models" | nil, items: [ { key:, label:, path:, icon:, current: } ] } ]
  # trail: [ { label:, path: } ] ending in the current page; project: { name: }; projects: [ { name:, path:, current: } ]
  # account: { name:, caption:, path:, logout_path: }; records_path: where the palette asks for records (nil: it does not)
  # host: :tenant, :admin or :portal; screens: the palette's extra destinations [ { label:, path:, icon:, hint: } ]
  def initialize(entries:, home_path:, trail:, account:, host: :tenant, screens: [], project: nil, projects: [], records_path: nil,
                 collapsed: false, fill: false, wide: false, bleed: false)
    @entries = entries
    @host = host
    @screens = screens
    @home_path = home_path
    @trail = trail
    @account = account
    @project = project
    @projects = projects
    @records_path = records_path
    @collapsed = collapsed
    @fill = fill
    @wide = wide
    @bleed = bleed
  end

  private

  def sidebar(docked:)
    AppShell::Sidebar.new(entries: @entries, home_path: @home_path, account: @account, host: @host, project: @project, projects: @projects, docked:, collapsed: @collapsed)
  end

  # `relative`: what is positioned inside the page (an sr-only input) stays clipped here, or it would stretch the document.
  # `bleed:`: the page runs edge to edge (a collection: tabs, toolbar and grid as bands), no gutter nor width cap.
  def main_classes
    return "relative flex min-h-0 flex-1 flex-col overflow-hidden #{PAGE_TRANSITION}" if @bleed

    [ "relative min-h-0 flex-1 px-6", (@fill ? "flex flex-col overflow-hidden" : "overflow-y-auto"), PAGE_TRANSITION ]
  end

  def page_classes
    return "flex min-h-0 flex-1 flex-col" if @bleed

    [ @fill ? "flex min-h-0 flex-1 flex-col py-6" : "py-6", ("mx-auto w-full max-w-[90rem]" unless @wide) ]
  end
end
