# The people list (P4) in its states: rows with avatar, groups, sign-in and last access; nobody yet;
# loading; and a list that could not load.
class ResourceListPreview < ViewComponent::Preview
  COLUMNS = [
    { key: :person, label: "Person", kind: :identity },
    { key: :groups, label: "Groups", kind: :tags },
    { key: :entry, label: "Sign-in", kind: :status },
    { key: :last_access, label: "Last access", kind: :text }
  ].freeze

  def self.row(id, name, email, groups, entry, tone, seen)
    { id:, label: name, url: "/users?record=#{id}",
      cells: { person: { name:, detail: email }, groups:, entry: { tone:, text: entry }, last_access: seen },
      actions: [ { label: "Open", href: "/users?record=#{id}", frame: RecordPanel::FRAME }, { label: "Edit", href: "/users/#{id}/edit" },
                 { label: "Remove", href: "/users/#{id}", method: :delete, tone: :danger, confirm: "Remove #{name}?" } ] }
  end

  ROWS = [
    row(1, "Mariana Souza", "mariana@acme.example", %w[ Owners Members ], "Password and code", :success, "now"),
    row(2, "Rafael Lima", "rafael@acme.example", %w[ Design Members Sales Support ], "Code by email", :success, "12 min ago"),
    row(3, "Ana Costa", "ana@acme.example", %w[ Members ], "Email not verified", :warning, "never signed in")
  ].freeze

  def default = render_with_template(locals: { rows: ROWS, current: 2 })

  def empty = render_with_template

  def loading = render_with_template

  def error = render_with_template
end
