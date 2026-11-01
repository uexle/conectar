# "What they can do" (D3): sentences per reach with the groups that grant them, and the empty line.
class AccessSummaryPreview < ViewComponent::Preview
  Permission = Struct.new(:project, :resource, :action, :scope, keyword_init: true)
  Role = Struct.new(:permissions)
  Group = Struct.new(:id, :name, :roles)

  def self.summary(groups: nil, readable: nil)
    groups ||= [
      Group.new(1, "Design", [ Role.new([ Permission.new(project: "*", resource: "users", action: "read", scope: "all"),
                                          Permission.new(project: "store", resource: "schema", action: "manage", scope: "all") ]) ]),
      Group.new(2, "Members", [ Role.new([ Permission.new(project: "*", resource: "groups", action: "read", scope: "own") ]) ]),
      Group.new(3, "Vault", [ Role.new([ Permission.new(project: "*", resource: "settings", action: "update", scope: "all") ]) ])
    ]
    Authorization::AccessSummary.new(groups:, environment: "Acme", projects: { "store" => "Store" }, readable:)
  end

  def default = render(AccessSummary.new(summary: self.class.summary))

  def empty = render(AccessSummary.new(summary: self.class.summary(groups: [])))

  def loading = render(Ui::Skeleton.new(lines: 3))

  def error = render(AccessSummary.new(summary: self.class.summary(readable: [ 1, 2 ])))
end
