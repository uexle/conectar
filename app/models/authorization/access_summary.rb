# What a set of groups lets a person do, in sentences (D3): one block per reach (the whole
# environment, then each project with a permission), each with its sentences and the groups that
# grant it. The person's sheet, the group, the role and the "add a person" preview read the same one.
#
# `groups`: groups with `roles: :permissions` loaded. `environment`: the name of the "*" reach.
# `projects`: project identifier => name. `resources`: names of published tables by identifier.
# `readable`: ids of the groups whose name the viewer may read (nil: all); the others count as
# "N other groups", so the sheet never names a group the viewer cannot see.
class Authorization::AccessSummary
  Block = Data.define(:reach, :label, :sentences, :via, :hidden)
  VERBS = %w[ read create update delete ].freeze

  # A role (or permissions still being edited) read as one source, for the role screens: it names
  # no group. `permissions` answer `project`, `resource`, `action` and `scope`; `project` and `scope`
  # may be nil (the control plane has neither).
  Source = Struct.new(:id, :name, :roles)
  Holder = Struct.new(:permissions)
  Grant = Struct.new(:project, :resource, :action, :scope)

  attr_reader :blocks

  def self.for_permissions(permissions, **options)
    new(groups: [ Source.new(0, "", [ Holder.new(permissions) ]) ], anonymous: true, **options)
  end

  def initialize(groups:, environment:, projects: {}, resources: {}, readable: nil, anonymous: false)
    @environment = environment
    @projects = projects
    @resources = resources
    @readable = readable&.to_set
    @anonymous = anonymous
    @blocks = build(groups)
  end

  def empty? = blocks.empty?

  private

  def build(groups)
    reaches = Hash.new { |hash, reach| hash[reach] = { grants: Hash.new { |grants, resource| grants[resource] = {} }, groups: [] } }
    groups.each do |group|
      group.roles.flat_map(&:permissions).each do |permission|
        reach = reaches[permission.try(:project).presence || "*"]
        scope = permission.try(:scope).presence || "all"
        grant = reach[:grants][permission.resource]
        Authorization::Checker::ACTIONS.fetch(permission.action, []).each do |action|
          grant[action] = scope unless grant[action] == "all"
        end
        reach[:groups] |= [ group ]
      end
    end

    reaches.sort_by { |reach, _| [ reach == "*" ? 0 : 1, reach_label(reach) ] }.map do |reach, entry|
      names = @anonymous ? [] : entry[:groups].select { |group| @readable.nil? || @readable.include?(group.id) }.map(&:name).sort
      Block.new(reach:, label: reach_label(reach), sentences: sentences(entry[:grants]), via: names, hidden: @anonymous ? 0 : entry[:groups].size - names.size)
    end
  end

  def reach_label(reach) = reach == "*" ? I18n.t("access_summary.environment", name: @environment) : @projects.fetch(reach, reach)

  # Resources with the same actions share a sentence; what reaches every record comes first, then
  # what reaches only the person's own.
  def sentences(grants)
    %w[ all own ].flat_map do |scope|
      by_actions = grants.each_with_object(Hash.new { |hash, key| hash[key] = [] }) do |(resource, actions), groups|
        chosen = VERBS.select { |action| actions[action] == scope }
        groups[chosen] << resource if chosen.any?
      end
      by_actions.map do |actions, resources|
        I18n.t("access_summary.sentence.#{scope}",
          verbs: actions.map { |action| I18n.t("access_summary.verbs.#{action}") }.to_sentence.upcase_first,
          resources: resources.map { |resource| resource_label(resource) }.sort.to_sentence)
      end
    end
  end

  def resource_label(resource)
    I18n.t("access_summary.resources.#{resource}", default: @resources.fetch(resource, resource))
  end
end
