# The shell on its own: the tenant's sidebar open and in the rail, without a project, the switcher
# with its menu open, the admin's and the portal's, and the dark theme. The page is a placeholder.
class AppShellPreview < ViewComponent::Preview
  def default = render_shell

  def collapsed = render_shell(collapsed: true)

  def no_project = render_shell(project: nil, projects: [])

  def switcher_open
    render_with_template(template: "app_shell_preview/switcher", locals: { project: PROJECTS.first, projects: PROJECTS })
  end

  def admin = render_shell(host: :admin, entries: ADMIN, project: nil, projects: [], caption: "Staff")

  def portal = render_shell(host: :portal, entries: PORTAL, project: nil, projects: [], caption: "Test")

  def dark = render_shell(dark: true)

  PROJECTS = [
    { name: "Loja Aurora", path: "#", current: true },
    { name: "Clínica Vida", path: "#", current: false }
  ].freeze
  ENTRIES = [
    { item: { key: "home", label: "Home", path: "#", icon: "house", current: false } },
    { item: { key: "projects", label: "Projects", path: "#", icon: "folders", current: false } },
    { section: "Tables", items: [
      { key: "model_1", label: "Orders", path: "#", icon: "rows", current: true },
      { key: "model_2", label: "Customers", path: "#", icon: "rows", current: false },
      { key: "models", label: "Structure", path: "#", icon: "table", current: false }
    ] },
    { section: "Team", items: [
      { key: "access", label: "People and access", path: "#", icon: "users", current: false },
      { key: "activity", label: "Activity", path: "#", icon: "pulse", current: false }
    ] },
    { section: "Configuration", items: [ { key: "settings", label: "Settings", path: "#", icon: "gear", current: false } ] }
  ].freeze
  ADMIN = [
    { item: { key: "home", label: "Home", path: "#", icon: "house", current: false } },
    { section: "Platform", items: [ { key: "organizations", label: "Organizations", path: "#", icon: "stack", current: true } ] },
    { section: "Team", items: [
      { key: "access", label: "People and access", path: "#", icon: "users", current: false },
      { key: "activity", label: "Activity", path: "#", icon: "pulse", current: false }
    ] }
  ].freeze
  PORTAL = [
    { item: { key: "home", label: "Home", path: "#", icon: "house", current: true } },
    { item: { key: "organization", label: "Environment", path: "#", icon: "stack", current: false } },
    { item: { key: "plan", label: "Plan", path: "#", icon: "invoice", current: false } }
  ].freeze

  private

  def render_shell(collapsed: false, dark: false, host: :tenant, entries: ENTRIES, caption: "Owner", project: PROJECTS.first, projects: PROJECTS)
    shell = AppShell.new(entries:, host:, home_path: "#", trail: [ { label: "Orders" } ],
                         account: { name: "Ana Lima", caption:, path: "#", logout_path: "#" },
                         project: project && { name: project[:name] }, projects:, collapsed:)
    render_with_template(template: "app_shell_preview/shell", locals: { shell:, dark:, tenant: host == :tenant })
  end
end
