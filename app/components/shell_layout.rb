# The widths and breakpoints of the shell, one constant per row of the two tables in style.md
# § Painéis, diálogos e faixas ("Painel × viewport × largura" and "Largura máxima por tipo de
# página"). Components read them from here instead of writing `max-w-*`, `sm:hidden` or `xl:block`
# of their own, so a viewport rule changes in one place.
module ShellLayout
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
end
