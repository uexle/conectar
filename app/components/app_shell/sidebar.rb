class AppShell
  # The navigation: lockup and collapse button, project switcher, the items under their sections and
  # the account at the foot. Docked it is the 240 px column (56 px rail, state on `data-collapsed`);
  # not docked it is the same content inside the narrow-screen drawer, which never collapses.
  class Sidebar < ViewComponent::Base
    DOCKED = "group/side hidden h-dvh shrink-0 flex-col gap-3 border-r border-ui-border bg-ui-sidebar p-2 md:flex w-60 data-[collapsed=true]:w-14 " \
             "motion-safe:transition-[width] motion-safe:duration-[220ms] motion-safe:ease-ui data-[collapsed=false]:[&_[role=tooltip]]:hidden"
    KICKER = "px-2 pb-1 font-ui-mono text-ui-kicker uppercase tracking-widest text-ui-text-3 group-data-[collapsed=true]/side:hidden"

    def initialize(entries:, home_path:, account:, project:, projects:, docked:, collapsed:)
      @entries = entries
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

    def toggle_label = @collapsed ? t("app_shell.expand") : t("app_shell.collapse")
  end
end
