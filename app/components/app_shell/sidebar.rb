class AppShell
  # The navigation: lockup and collapse button, project switcher (or, on admin and portal, the host's
  # label in its place), the items under their sections and
  # the account at the foot. Docked it is the 240 px column (56 px rail, state on `data-collapsed`);
  # not docked it is the same content inside the narrow-screen drawer, which never collapses.
  class Sidebar < ViewComponent::Base
    DOCKED = "group/side hidden h-dvh shrink-0 flex-col gap-3 border-r border-ui-border bg-ui-sidebar p-2 md:flex w-60 data-[collapsed=true]:w-14 " \
             "motion-safe:transition-[width] motion-safe:duration-[220ms] motion-safe:ease-ui data-[collapsed=false]:[&_[role=tooltip]]:hidden [view-transition-name:shell-side] [view-transition-class:chrome]"
    KICKER = "px-2.5 pb-1 font-ui-mono text-ui-kicker uppercase tracking-widest text-ui-text-3 #{AppShell::RAIL_FADE}"
    # Rows that open and close their height (grid 0fr/1fr), so the sections do not jump when the rail starts.
    ROW = "grid transition-[grid-template-rows] duration-[220ms] ease-ui motion-reduce:transition-none"
    SEARCH = "flex h-8 w-full cursor-pointer items-center gap-2.5 rounded-ui-md px-2.5 text-left text-ui-body text-ui-text-3 transition-colors duration-[120ms] ease-ui " \
             "hover:bg-ui-muted #{Ui::Base::FOCUS_RING}"
    LOCKUP = "inline-flex w-[7.5rem] shrink-0 items-center overflow-hidden rounded-ui-sm pr-2 transition-[width,padding,visibility] duration-[220ms] ease-ui " \
             "motion-reduce:transition-none group-data-[collapsed=true]/side:invisible group-data-[collapsed=true]/side:w-0 group-data-[collapsed=true]/side:pr-0 #{Ui::Base::FOCUS_RING}"

    HOST_LABEL = "flex h-8 shrink-0 items-center gap-2 px-2.5 text-ui-text-3"
    # The shield marks the admin; the portal has only its kicker.
    HOST_ICONS = { admin: "shield" }.freeze

    def initialize(entries:, home_path:, account:, project:, projects:, docked:, collapsed:, host: :tenant)
      @entries = entries
      @host = host
      @home_path = home_path
      @account = account
      @project = project
      @projects = projects
      @docked = docked
      @collapsed = collapsed
      @uid = SecureRandom.hex(4)
    end

    private

    def root_attributes
      return { class: "flex flex-col gap-3 [&_[role=tooltip]]:hidden" } unless @docked

      { id: "app-shell-sidebar", class: DOCKED, data: { collapsed: @collapsed, app_shell_target: "sidebar" } }
    end

    def root_tag = @docked ? :aside : :div

    def section_label_id(index) = "sidebar-#{@uid}-section-#{index}"

    def toggle_attributes
      { aria: { expanded: !@collapsed, controls: "app-shell-sidebar" },
        data: { action: "app-shell#toggle", app_shell_target: "toggle",
                app_shell_collapse_label: t("app_shell.collapse"), app_shell_expand_label: t("app_shell.expand") } }
    end

    def host_label? = @project.nil? && @host != :tenant

    def toggle_label = @collapsed ? t("app_shell.expand") : t("app_shell.collapse")
  end
end
