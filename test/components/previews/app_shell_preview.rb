# The tenant shell on its own: sidebar open and in the rail, without a project, the switcher with
# its menu open, and the dark theme. The page is a placeholder.
class AppShellPreview < ViewComponent::Preview
  def default = render_shell

  def collapsed = render_shell(collapsed: true)

  def no_project = render_shell(project: nil, projects: [])

  def switcher_open
    render_with_template(template: "app_shell_preview/switcher", locals: { project: PROJECTS.first, projects: PROJECTS })
  end

  def dark = render_shell(dark: true)

  PROJECTS = [
    { name: "Loja Aurora", path: "#", current: true },
    { name: "Clínica Vida", path: "#", current: false }
  ].freeze
  ENTRIES = [
    { item: { key: "home", label: "Home", path: "#", icon: "house", current: false } },
    { item: { key: "projects", label: "Projects", path: "#", icon: "folders", current: false } },
    { section: "Models", items: [
      { key: "models", label: "Models", path: "#", icon: "stack", current: false },
      { key: "model_1", label: "Orders", path: "#", icon: "stack-simple", current: true },
      { key: "model_2", label: "Customers", path: "#", icon: "stack-simple", current: false }
    ] },
    { section: "Access", items: [
      { key: "users", label: "Users", path: "#", icon: "user-list", current: false },
      { key: "groups", label: "Groups", path: "#", icon: "users-three", current: false },
      { key: "roles", label: "Roles", path: "#", icon: "key", current: false }
    ] },
    { section: "Configuration", items: [
      { key: "settings", label: "Settings", path: "#", icon: "gear", current: false },
      { key: "account", label: "Account", path: "#", icon: "user", current: false }
    ] }
  ].freeze

  private

  def render_shell(collapsed: false, dark: false, project: PROJECTS.first, projects: PROJECTS)
    shell = AppShell.new(entries: ENTRIES, home_path: "#", trail: [ { label: "Models", path: "#" }, { label: "Orders" } ],
                         account: { name: "Ana Lima", caption: "Owner", path: "#", logout_path: "#" },
                         project: project && { name: project[:name] }, projects:, collapsed:)
    render_with_template(template: "app_shell_preview/shell", locals: { shell:, dark: })
  end
end
