class AppShell
  # The current project and the way to another one: a Ui::Menu of links to /{identifier}. In the
  # rail only the avatar shows; its name stays the button's accessible name.
  class ProjectSwitcher < ViewComponent::Base
    TRIGGER = "flex h-10 w-full items-center gap-2 rounded-ui-lg border border-ui-border bg-ui-surface px-2 text-left text-ui-body font-medium text-ui-text " \
              "transition-colors duration-[120ms] ease-ui hover:bg-ui-muted " \
              "group-data-[collapsed=true]/side:size-10 group-data-[collapsed=true]/side:justify-center group-data-[collapsed=true]/side:px-0 #{Ui::Base::FOCUS_RING}"

    def initialize(project:, projects:, open: false)
      @project = project
      @projects = projects
      @open = open
      @uid = "project-switcher-#{SecureRandom.hex(4)}"
    end

    private

    def panel_id = "#{@uid}-panel"
  end
end
