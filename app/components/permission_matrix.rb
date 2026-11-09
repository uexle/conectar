# What a role may do (P4, D4): the General card with the resources of the whole environment first,
# then the card "all projects" (one row per published table that exists today) and one card per
# project with five ready-made profiles that only fill the boxes. One card is open at a time (an
# accordion, General included): the first that grants something, else General. The profile is the screen's state: it comes from
# the saved permissions (a profile that matches them exactly, otherwise "custom", the sixth option,
# shown but never filling anything) and the boxes are the
# truth; the form posts `permissions[section][resource][actions][]` and `[scope]`, one row per
# resource, and the profiles themselves are never posted. `permission-matrix` (Stimulus) fills the
# boxes with PROFILES and finds the profile again when one changes.
#
# `matrix`: [ section, resource ] => { actions:, scope: } as Role#permission_matrix gives it.
# `projects`: [ { id:, name:, tables: [ { identifier:, name:, owned: } ] } ]; `tables`: the same
# rows across projects. `kind: :platform` is the control plane: only General, no scope, no profiles.
# Below `sm` the same inputs lay out as the approved mobile design (MobilePapel): each row is the
# name with "Which" as a bare select, then the four actions as toggles that split the width; the
# open card goes to the top (the controller moves it). The selects there (`scope_pick`, `profile_pick`)
# are never read by the server: the controller copies them to the radios that are posted, so no field
# is posted twice. `summary`/`outside`: the saved role in sentences, a callout shown only there.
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
  CHECK = "peer m-0 size-4 cursor-pointer accent-ui-accent disabled:cursor-not-allowed max-sm:sr-only #{Ui::Base::FOCUS_RING}"
  ROW = "max-sm:grid max-sm:grid-cols-4 max-sm:gap-2 max-sm:px-4 max-sm:py-3"
  # A checkbox on a wide screen; below `sm`, a 40 px toggle with the action's name (44 px to touch).
  TOGGLE = "inline-flex items-center justify-center max-sm:relative max-sm:h-10 max-sm:w-full max-sm:cursor-pointer max-sm:gap-1 " \
           "max-sm:rounded-ui-md max-sm:border max-sm:border-ui-border max-sm:bg-ui-surface max-sm:text-ui-cell max-sm:text-ui-text " \
           "max-sm:after:absolute max-sm:after:inset-x-0 max-sm:after:-inset-y-0.5 " \
           "max-sm:has-checked:border-ui-accent max-sm:has-checked:bg-ui-accent-soft max-sm:has-checked:font-medium max-sm:has-checked:text-ui-accent " \
           "max-sm:has-focus-visible:outline-2 max-sm:has-focus-visible:outline-offset-2 max-sm:has-focus-visible:outline-ui-accent " \
           "max-sm:has-disabled:cursor-not-allowed max-sm:has-disabled:opacity-50"
  # The whole header of a closed card opens it below `sm`; the chevron sits at its right edge.
  OPENER = "absolute inset-0 flex cursor-pointer items-center justify-end rounded-ui-lg px-4 sm:hidden group-data-[open=true]:hidden #{Ui::Base::FOCUS_RING}"
  HEAD = "px-3 py-2 text-ui-caption font-medium text-ui-text-2"
  CELL = "px-3 py-2"

  Row = Data.define(:section, :key, :label, :hint, :kind, :owned, :actions, :scope, :reach, :scoped) do
    def state = actions.empty? ? nil : [ actions.sort, kind == :table && owned ? scope : "all" ]
    def expectation_kind = kind == :schema ? "schema" : (owned ? "owned" : "unowned")
  end
  Card = Data.define(:id, :title, :subtitle, :rows, :profile, :open, :locked, :general)

  def initialize(matrix:, kind: :tenant, projects: [], tables: [], editable: true, locked: false, environment: nil, summary: nil, outside: [])
    @matrix = matrix
    @summary = summary
    @outside = outside
    @kind = kind
    @projects = projects
    @tables = tables
    @editable = editable
    @locked = locked
  end

  private

  def platform? = @kind == :platform

  # The environment's sentences as they are, each project's after its name, then the projects it misses.
  def summary_text
    parts = @summary.blocks.map do |block|
      sentences = block.sentences.map { |sentence| sentence.match?(/[.!?]\z/) ? sentence : "#{sentence}." }.join(" ")
      block.reach == "*" ? sentences : t("permission_matrix.summary.in", reach: block.label, sentences:)
    end
    parts << t("permission_matrix.summary.outside", projects: @outside.to_sentence) if @outside.any?
    parts.any? ? parts.join(" ") : t("permission_matrix.summary.empty")
  end

  def catalog = platform? ? Platform::Catalog : Authorization::Catalog

  def cards
    @cards ||= begin
      list = [ general_card ]
      list << table_card("*", t("permission_matrix.all_projects"), @tables, t("permission_matrix.all_projects_hint")) unless @tables.empty? && @projects.empty?
      list += @projects.map { |project| table_card(project[:id], project[:name], project[:tables], t("permission_matrix.tables", count: project[:tables].size)) }
      first_open = list.find { |card| granted?(card) } || list.first
      list.map { |card| card.with(open: card.equal?(first_open)) }
    end
  end

  def granted?(card) = card.rows.any? { |row| row.actions.any? }

  def accordion? = cards.size > 1

  # What a closed card says beside its button: the profile of a project, how many areas in General.
  def closed_label(card)
    return profile_label(card) unless card.general

    t("permission_matrix.general_count", count: card.rows.count { |row| row.actions.any? })
  end

  def toggle_label(card)
    return t("permission_matrix.view") if disabled?(card)

    granted?(card) ? t("permission_matrix.edit") : t("permission_matrix.give_access")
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

  # Scoped areas say it with their own options ("same group"); the others reach the whole environment.
  def reach_for(_resource, scoped)
    return if platform? || scoped

    t("permission_matrix.reach.all")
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

  def profile_options = (PROFILES.keys + [ "custom" ]).map { |profile| [ t("permission_matrix.profiles.#{profile}"), profile ] }

  def profile_label(card) = t("permission_matrix.profiles.#{card.profile || "custom"}")

  def disabled?(card = nil) = !@editable || card&.locked

  def field(row, name) = "permissions[#{row.section}][#{row.key}][#{name}]"

  def box_id(row, action) = "perm_#{row.section}_#{row.key}_#{action}".gsub(/[^a-zA-Z0-9_-]/, "_")

  def action_applies?(row, action) = catalog.ui_actions_for(row.key).include?(action)

  # In General, `own` of people, groups and roles is the actor's own groups.
  def scope_options(row)
    own = row.kind == :general ? t("permission_matrix.scopes.same_group") : t("permission_matrix.scopes.own")
    [ [ own, "own" ], [ t("permission_matrix.scopes.all"), "all" ] ]
  end
end
