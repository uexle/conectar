# What a role may do (P4, D4): one card per project with five ready-made profiles that only fill the
# boxes, the card "all projects" (one row per published table that exists today) and the General
# card with the resources of the whole environment. The profile is the screen's state: it comes from
# the saved permissions (a profile that matches them exactly, otherwise custom) and the boxes are the
# truth; the form posts `permissions[section][resource][actions][]` and `[scope]`, one row per
# resource, and the profiles themselves are never posted. `permission-matrix` (Stimulus) fills the
# boxes with PROFILES and finds the profile again when one changes.
#
# `matrix`: [ section, resource ] => { actions:, scope: } as Role#permission_matrix gives it.
# `projects`: [ { id:, name:, tables: [ { identifier:, name:, owned: } ] } ]; `tables`: the same
# rows across projects. `kind: :platform` is the control plane: only General, no scope, no profiles.
# `locked`: the role has `*` in "*" (outside the matrix): it covers every box, a notice says so and
# the boxes are shown as they are, off.
class PermissionMatrix < ViewComponent::Base
  ACTIONS = %w[ read create update delete ].freeze
  # Per profile and kind of row: [ actions, scope ], or nil for nothing.
  PROFILES = {
    "none" => { "owned" => nil, "unowned" => nil, "schema" => nil },
    "read" => { "owned" => [ %w[ read ], "all" ], "unowned" => [ %w[ read ], "all" ], "schema" => nil },
    "own" => { "owned" => [ ACTIONS, "own" ], "unowned" => [ %w[ read ], "all" ], "schema" => nil },
    "all" => { "owned" => [ ACTIONS, "all" ], "unowned" => [ ACTIONS, "all" ], "schema" => nil },
    "admin" => { "owned" => [ ACTIONS, "all" ], "unowned" => [ ACTIONS, "all" ], "schema" => [ ACTIONS, "all" ] }
  }.freeze
  CARD = "group flex flex-col rounded-ui-lg border border-ui-border bg-ui-surface font-ui text-ui-text data-[open=true]:border-ui-accent"
  CHECK = "m-0 size-4 cursor-pointer accent-ui-accent disabled:cursor-not-allowed #{Ui::Base::FOCUS_RING}"
  HEAD = "px-3 py-2 text-ui-caption font-medium text-ui-text-2"
  CELL = "px-3 py-2"

  Row = Data.define(:section, :key, :label, :hint, :kind, :owned, :actions, :scope, :reach, :scoped) do
    def state = actions.empty? ? nil : [ actions.sort, kind == :table && owned ? scope : "all" ]
    def expectation_kind = kind == :schema ? "schema" : (owned ? "owned" : "unowned")
  end
  Card = Data.define(:id, :title, :subtitle, :rows, :profile, :open, :locked, :general)

  def initialize(matrix:, kind: :tenant, projects: [], tables: [], editable: true, locked: false, environment: nil)
    @matrix = matrix
    @kind = kind
    @projects = projects
    @tables = tables
    @editable = editable
    @locked = locked
  end

  private

  def platform? = @kind == :platform

  def catalog = platform? ? Platform::Catalog : Authorization::Catalog

  def cards
    @cards ||= begin
      project_cards = @projects.map { |project| table_card(project[:id], project[:name], project[:tables], t("permission_matrix.tables", count: project[:tables].size)) }
      project_cards << table_card("*", t("permission_matrix.all_projects"), @tables, t("permission_matrix.all_projects_hint")) unless @tables.empty? && @projects.empty?
      first_open = project_cards.find { |card| card.profile != "none" } || project_cards.first
      project_cards = project_cards.map { |card| card.with(open: card.equal?(first_open)) }
      [ *project_cards, general_card ]
    end
  end

  def table_card(section, title, tables, subtitle)
    rows = tables.map { |table| table_row(section, table[:identifier], table[:name], table[:owned] ? :owned : :unowned) }
    rows << table_row(section, "schema", t("permission_matrix.schema"), :schema)
    Card.new(id: section, title:, subtitle:, rows:, profile: profile_of(rows), open: false, locked: @locked, general: false)
  end

  def table_row(section, key, label, kind)
    cell = cell(section, key)
    Row.new(section:, key:, label:, hint: t("permission_matrix.hints.#{kind}"), kind: kind == :schema ? :schema : :table,
      owned: kind == :owned, actions: cell[:actions], scope: cell[:scope], reach: nil, scoped: kind == :owned)
  end

  def general_card
    resources = platform? ? Platform::Catalog.resources : Authorization::Catalog.tenant_wide_resources
    rows = resources.map do |resource|
      cell = cell("*", resource, wildcard: false)
      scoped = !platform? && Authorization::Catalog::SCOPED_RESOURCES.include?(resource)
      Row.new(section: "*", key: resource, label: t("permission_matrix.areas.#{resource}", default: resource), hint: nil, kind: :general,
        owned: false, actions: cell[:actions], scope: scoped ? cell[:scope] : "all", reach: reach_for(resource, scoped), scoped:)
    end
    Card.new(id: "*general", title: t("permission_matrix.general"), subtitle: t("permission_matrix.#{platform? ? "platform_hint" : "general_hint"}"),
      rows:, profile: nil, open: true, locked: @locked, general: true)
  end

  def reach_for(resource, scoped)
    return if platform?

    t("permission_matrix.reach.#{resource}", default: scoped ? "" : t("permission_matrix.reach.all"))
  end

  # The boxes of a row: its own cell plus the project's `*`, which covers every row of the card, and
  # the environment's `*` (a locked role), which covers all of them.
  def cell(section, key, wildcard: true)
    cells = [ @matrix[[ section, key ]], (@matrix[[ section, "*" ]] if wildcard && section != "*"), @matrix[[ "*", "*" ]] ].compact
    actions = cells.flat_map { |item| item[:actions] }.uniq
    { actions:, scope: cells.any? { |item| item[:scope] == "all" } ? "all" : (cells.first&.dig(:scope) || "own") }
  end

  def profile_of(rows)
    PROFILES.each_key.find do |profile|
      rows.all? do |row|
        expected = PROFILES.fetch(profile).fetch(row.expectation_kind)
        row.state == (expected && [ expected[0].sort, expected[1] ])
      end
    end
  end

  def profile_options = PROFILES.keys.map { |profile| [ t("permission_matrix.profiles.#{profile}"), profile ] }

  def profile_label(card) = t("permission_matrix.profiles.#{card.profile || "custom"}")

  def disabled?(card = nil) = !@editable || card&.locked

  def field(row, name) = "permissions[#{row.section}][#{row.key}][#{name}]"

  def box_id(row, action) = "perm_#{row.section}_#{row.key}_#{action}".gsub(/[^a-zA-Z0-9_-]/, "_")

  def action_applies?(row, action) = catalog.ui_actions_for(row.key).include?(action)

  def scope_options = [ [ t("permission_matrix.scopes.own"), "own" ], [ t("permission_matrix.scopes.all"), "all" ] ]
end
