# The ⌘ K palette of the shell, on the three hosts: a search box over three groups. "Go to" is the
# sidebar's own entries, the screens an area item stands for besides its destination (with the area as
# hint), the account and the projects (rendered here, so one source with the sidebar); "Records" comes
# from the server as the person types, on the tenant only; "Actions" are read by the command-palette controller from the page
# when it opens: any element with `data-command` (see ChromeHelper#command_attributes). The dialog
# is the native one like Ui::Dialog, without its title bar, which a search box has no use for.
class CommandPalette < ViewComponent::Base
  DIALOG = "#{Ui::Dialog::SURFACE} mx-auto mt-[12dvh] mb-auto w-[min(640px,calc(100%-2rem))] max-w-none rounded-ui-xl " \
           "scale-[.98] open:scale-100 open:starting:scale-[.98] motion-reduce:scale-100 motion-reduce:open:starting:scale-100"
  ROW = "flex h-9 w-full cursor-default items-center gap-2.5 rounded-ui-md px-2 text-left text-ui-body text-ui-text no-underline " \
        "aria-selected:bg-ui-muted"
  ICON = "size-4 shrink-0 text-ui-text-3"
  # Actions alone carry their icon in an outlined square.
  ACTION_ICON = "inline-flex size-6 shrink-0 items-center justify-center rounded-ui-md border border-ui-border bg-ui-surface text-ui-text-2 [&>svg]:size-3.5"
  HINT = "shrink-0 text-ui-caption text-ui-text-3"
  KICKER = "px-2 pt-2 pb-1 font-ui-mono text-ui-kicker uppercase tracking-widest text-ui-text-3"
  NOTE = "px-2 py-2 text-ui-cell text-ui-text-3"
  # While G waits for its letter and the sidebar is out of sight (narrow screen, rail): the sequence and
  # its destinations, at the foot of the screen, layer 1. The keyboard controller shows it.
  CHIP = "pointer-events-none fixed inset-x-0 bottom-4 z-50 mx-auto hidden w-fit max-w-[calc(100%-2rem)] flex-wrap items-center justify-center " \
         "gap-x-3 gap-y-1.5 rounded-ui-lg border border-ui-border bg-ui-surface px-3 py-2 text-ui-caption text-ui-text-2 shadow-ui-1 " \
         "group-data-[go-armed=chip]/shell:flex"

  # entries: AppShell's; screens: [ { label:, path:, icon:, hint: } ] with no item of their own; projects: [ { name:, path:, current: } ];
  # account: AppShell's, which the sidebar leaves to the profile menu but a palette still goes to; records_path: where to ask
  # for records (nil: no group).
  def initialize(entries:, screens: [], projects: [], account: nil, records_path: nil)
    @entries = entries
    @screens = screens
    @account = account
    @projects = projects
    @records_path = records_path
    @uid = "command-palette-#{SecureRandom.hex(4)}"
  end

  def before_render
    @destinations = destinations(@entries) + @screens.map { |screen| screen.slice(:label, :path, :icon, :hint) } + account_destination + switches(@projects)
  end

  private

  def destinations(entries)
    entries.flat_map do |entry|
      next [ entry[:item].merge(hint: nil) ] unless entry[:section]

      entry[:items].map { |item| item.merge(hint: entry[:section]) }
    end.map { |item| item.slice(:label, :path, :icon, :hint).merge(go: AppShell::GO[item[:key]&.to_sym]) }
  end

  def account_destination
    return [] unless @account && destinations(@entries).none? { |destination| destination[:path] == @account[:path] }

    [ { label: t("app_shell.account"), path: @account[:path], icon: "user", hint: nil, go: AppShell::GO[:account] } ]
  end

  def switches(projects)
    projects.reject { |project| project[:current] }.map do |project|
      { label: t("command_palette.switch_project", name: project[:name]), path: project[:path], icon: "folders", hint: t("app_shell.project") }
    end
  end

  def go_destinations = @destinations.select { |destination| destination[:go] }

  def placeholder = t(@records_path ? "command_palette.placeholder" : "command_palette.placeholder_without_records")

  def listbox_id = "#{@uid}-listbox"

  def option_id(index) = "#{@uid}-go-#{index}"

  def search_text(destination) = [ destination[:label], destination[:hint] ].compact.join(" ")

  def dialog_attributes
    { id: @uid, aria: { label: t("command_palette.title") }, class: DIALOG,
      data: { command_palette_target: "dialog", action: "click->command-palette#backdrop close->command-palette#closed",
              records_url: @records_path, empty: t("command_palette.empty"), loading: t("command_palette.loading"),
              error: t("command_palette.error"), count_one: I18n.t("command_palette.count.one"), count_other: I18n.t("command_palette.count.other") }.compact }
  end

  def input_attributes
    { type: :text, role: "combobox", autocomplete: "off", spellcheck: false, placeholder:,
      aria: { label: placeholder, autocomplete: "list", expanded: true, controls: listbox_id, activedescendant: nil },
      class: "h-12 min-w-0 flex-1 bg-transparent text-ui-body text-ui-text outline-hidden placeholder:text-ui-text-3",
      data: { command_palette_target: "input", action: "input->command-palette#search keydown->command-palette#keydown" } }
  end
end
