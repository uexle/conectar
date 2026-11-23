# The shell of the new interface on the three hosts: sidebar, top bar (AppShell::Topbar) and the page.
# It takes data already resolved by the layout (labels, paths, which item is current), so it knows
# nothing of authorization. The narrow-screen
# navigation is the same Sidebar inside a Ui::Drawer.
class AppShell < ViewComponent::Base
  # The widths and breakpoints of the shell, one constant per row of the two tables in style.md
  # § Painéis, diálogos e faixas ("Painel × viewport × largura" and "Largura máxima por tipo de
  # página"). Components read them from here instead of writing `max-w-*`, `sm:hidden` or `xl:block`
  # of their own, so a viewport rule changes in one place.
  # Reading and forms (Account, Settings, a sheet on its own page, the edit pages, the portal's
  # pages): 720 px. The record's and the role's page: 1152. Lists and the grid take the whole width.
  READING = "max-w-[720px]"
  WIDE = "max-w-[1152px]"

  # The side panel (RecordPanel and DetailPanel): the whole screen below lg, 480 px from lg up
  # (over the list, against the right edge, until xl; beside it from xl). The content is one pixel
  # narrower, inside the frame's left hairline.
  PANEL = "lg:w-[480px] lg:*:w-[479px]"

  # Section navigation. A page (SettingsLayout, a DetailPanel on its own page) shows its sections as
  # tabs below xl and "On this page" from xl; a DetailPanel in the side panel shows tabs while the
  # panel takes the screen (below lg) and stacks the sections beside the list.
  TABS = { page: "xl:hidden", panel: "lg:hidden" }.freeze
  # What waits behind another tab, and what the tab already says (a section's title).
  TAB_HIDDEN = { page: "max-xl:hidden", panel: "max-lg:hidden" }.freeze
  TAB_SR_ONLY = { page: "max-xl:sr-only", panel: "max-lg:sr-only" }.freeze
  # The side columns of a page ("On this page", ContextRail): 260 px, from xl up.
  ASIDE = "hidden xl:block"

  # What the rail takes away fades out and drops from the accessibility tree at the end (visibility
  # is discrete, so it stays until the opacity is done), while everything that stays keeps its place.
  RAIL_FADE = "transition-[opacity,visibility] duration-[160ms] ease-ui motion-reduce:transition-none " \
              "group-data-[collapsed=true]/side:invisible group-data-[collapsed=true]/side:opacity-0"

  # The letter after G that goes to a destination, by the navigation key of its item (docs/reference/keyboard.md).
  # Only the destinations the person sees are rendered, so only theirs have a key; the keyboard controller
  # follows the palette's row and shows the letter on the sidebar's item (or the chip without a sidebar).
  # One map for the three hosts: no two keys of one host share a letter.
  GO = { home: "H", projects: "P", models: "S", access: "U", activity: "A", settings: "C",
         organizations: "O", organization: "E", plan: "P", account: "M" }.freeze

  # While G waits for its letter, the sidebar's letters show and the rest of the screen dims a little:
  # the veil at half strength, over the column of the top bar and the page, never catching the pointer.
  GO_VEIL = "pointer-events-none absolute inset-0 z-40 bg-ui-veil opacity-0 transition-opacity duration-[160ms] ease-ui " \
            "motion-reduce:transition-none group-data-[go-armed]/shell:opacity-50"
  # The letter a sidebar item (or the profile, for Account) shows while G is armed, and only then.
  GO_HINT = "hidden group-data-[go-armed=sidebar]/shell:inline-flex"

  # The page is what moves between two screens; the sidebar and the top bar have names of their own and stay.
  # The page is a focus target (skip link, a dialog giving focus back), never a control: no ring on it, only on what is inside.
  MAIN_BASE = "relative min-h-0 flex-1 focus:outline-none"
  PAGE_TRANSITION = "[view-transition-name:shell-page]"

  # What the Topbar draws on its right, in this order; there is no generic slot (P1).
  renders_one :presence
  renders_one :modes
  renders_one :api
  renders_one :theme

  # entries: [ { section: "Models" | nil, items: [ { key:, label:, path:, icon:, current: } ] } ]
  # trail: [ { label:, path: } ] ending in the current page; project: { name: }; projects: [ { name:, path:, current: } ]
  # account: { name:, caption:, path:, logout_path: }; records_path: where the palette asks for records (nil: it does not)
  # screens: the palette's extra destinations [ { label:, path:, icon:, hint: } ]
  def initialize(entries:, home_path:, trail:, account:, screens: [], project: nil, projects: [], records_path: nil,
                 collapsed: false, fill: false, wide: false, bleed: false)
    @entries = entries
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
    AppShell::Sidebar.new(entries: @entries, home_path: @home_path, account: @account, project: @project, projects: @projects, docked:, collapsed: @collapsed)
  end

  # `relative`: what is positioned inside the page (an sr-only input) stays clipped here, or it would stretch the document.
  # `bleed:`: the page runs edge to edge (a collection: tabs, toolbar and grid as bands), no gutter nor width cap.
  def main_classes
    return "#{MAIN_BASE} flex flex-col overflow-hidden #{PAGE_TRANSITION}" if @bleed

    [ "#{MAIN_BASE} px-4 md:px-6", (@fill ? "flex flex-col overflow-hidden" : "overflow-y-auto"), PAGE_TRANSITION ]
  end

  def page_classes
    return "flex min-h-0 flex-1 flex-col" if @bleed

    [ @fill ? "flex min-h-0 flex-1 flex-col py-6" : "py-6", ("mx-auto w-full max-w-[90rem]" unless @wide) ]
  end
end
