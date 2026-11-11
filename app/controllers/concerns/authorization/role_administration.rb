# Role screens of staff and tenant (People and access): a card list with the role's sheet beside it
# (`?record=ID`, reading only), the role's own page (`/roles/:id`, what it allows in sentences), its
# editor (`/roles/:id/edit`, name and PermissionMatrix) and "new role" in a dialog. The controller says what is its host's: the class, the scopes, the paths,
# the groups and people a role reaches, and what its permission rows carry besides resource and
# action.
module Authorization::RoleAdministration
  extend ActiveSupport::Concern
  include Authorization::PeopleArea

  PER_PAGE = 21

  included do
    helper_method :roles_list_path, :role_page_path, :role_edit_path, :permitted_roles?,
      :list_query, :list_page, :people_roles_path, :people_environment, :people_host, :editor_return_path, :role_summary_path
    before_action :enforce_roles_access
  end

  def index
    load_list
    load_panel if params[:record].present?
    render "roles/index"
  end

  # The role's own page: who has it and what it allows, in sentences. Editing is on `edit`.
  def show
    load_sheet(find_role(:read))
    render "roles/show"
  end

  # The editor: the name and the matrix.
  def edit
    load_editor(find_role(:update))
    render "roles/edit"
  end

  def create
    @new_role = role_class.new(created_role_params)
    if @new_role.save
      toast_created!
      redirect_to role_edit_path(@new_role)
    else
      load_list
      render "roles/index", status: :unprocessable_entity
    end
  end

  # The editor's summary while the boxes change: what they would allow, the sentences the saved role
  # lacks marked new. Nothing is saved; the same rows `update` would write. POST, because a role over
  # many projects does not fit in a query string.
  def summary
    role = find_role(:update)
    preload_role(role)
    saved = permissions_summary(role.permissions)
    draft = if role_locked?(role) then saved
    else
      klass = role_class.reflect_on_association(:permissions).klass
      permissions_summary((permission_tuples_from_params + preserved_permission_tuples(role)).map { |tuple| klass.new(tuple) })
    end
    render RoleSummary.new(summary: draft, saved:, outside: projects_without_access(draft, role), saved_outside: projects_without_access(saved, role)), layout: false
  end

  def update
    @role = find_role(:update)
    tuples = permission_tuples_from_params
    ok = role_class.transaction do
      done = role_params.empty? || @role.update(role_params)
      done &&= @role.replace_permissions!(tuples + preserved_permission_tuples(@role), actor: permission_user) if replaces_permissions? && !role_locked?(@role)
      raise ActiveRecord::Rollback unless done

      true
    end

    if ok
      toast_updated!
      redirect_to role_page_path(@role)
    else
      load_editor(@role, matrix: (role_class.permission_matrix_for(tuples) if replaces_permissions? && !role_locked?(@role)))
      render "roles/edit", status: :unprocessable_entity
    end
  end

  def destroy
    @role = find_role(:delete)
    if @role.destroy
      toast_deleted!
      redirect_to roles_list_path
    else
      toast_alert!(@role.errors.full_messages)
      redirect_to role_page_path(@role)
    end
  end

  private
  def permitted_roles?(action) = permission_user.allow?(:roles, action, **administration_context)

  # Discard goes back where the editor was opened from: the role's page, or the list with its sheet.
  def editor_return_path(role) = params[:from] == "show" ? role_page_path(role) : roles_list_path(record: role.id)

  def people_allowed?(resource, action) = permission_user.allow?(resource, action, **people_context)

  def list_query
    params.permit(:q).to_h.compact_blank.symbolize_keys
  end

  def list_page
    number = (@page&.page || params[:page]).to_i
    number > 1 ? { page: number } : {}
  end

  def enforce_roles_access
    action = Permission::ACTIONS.fetch(action_name)
    return if permission_user&.allow?(:roles, action, **administration_context)

    audit_denied_request("roles")
    raise ActiveRecord::RecordNotFound
  end

  def role_params
    key = role_class.model_name.param_key
    return {} unless params[key]

    params.expect(key => [ :name ])
  end

  def created_role_params
    params.expect(role_class.model_name.param_key => [ :name ])
  end

  def replaces_permissions? = params.key?(:permissions) || params[:matrix].present?

  # The rows of the form, one per resource of a section (the project, or "*" for the environment).
  # All four actions in a row are one `manage`; a project whose every table and structure is
  # `manage` `all` is one `{project, "*", manage, all}` row. The form never creates `*` in "*".
  def permission_tuples_from_params
    catalog = role_class.permission_catalog
    tuples = []
    params.fetch(:permissions, {}).each do |section, resources|
      resources.each do |resource, attrs|
        next if section == "*" && resource == "*"

        actions = Array(attrs[:actions]).map(&:to_s)
        actions = catalog.ui_actions if actions.include?("manage")
        actions &= catalog.ui_actions_for(resource)
        next if actions.empty?

        context = permission_row_context(section, resource, attrs)
        actions = [ "manage" ] if actions.sort == catalog.ui_actions.sort
        actions.each { |action| tuples << { resource:, action:, **context } }
      end
    end
    collapse_administered_projects(tuples)
  end

  def collapse_administered_projects(tuples)
    matrix_projects.each do |project|
      id = project[:id]
      mine = tuples.select { |tuple| tuple[:project] == id }
      rows = project[:tables].map { |table| table[:identifier] } + [ "schema" ]
      next unless rows.all? { |row| mine.any? { |tuple| tuple.values_at(:resource, :action, :scope) == [ row, "manage", "all" ] } }

      tuples = (tuples - mine) + [ { project: id, resource: "*", action: "manage", scope: "all" } ]
    end
    tuples
  end

  def permissions_summary(permissions)
    Authorization::AccessSummary.for_permissions(permissions, environment: people_environment, **summary_names)
  end

  # The projects the sentences say nothing about: each gets its own card that says so.
  def projects_without_access(summary, role)
    return [] if role_locked?(role)

    reached = summary.blocks.map(&:reach)
    matrix_projects.reject { |project| reached.include?(project[:id]) }.map { |project| project[:name] }
  end

  # Projects and published tables the matrix offers; the tenant's controller fills them.
  def matrix_projects = []
  def matrix_tables = []
  def preserved_permission_tuples(_role) = []
  def role_locked?(_role) = false

  def load_list
    @new_role ||= role_class.new
    scope = listed_roles
    scope = scope.listing(q: list_query[:q]).unscope(:order) if list_query[:q].present?
    table = role_class.arel_table
    protected_first = Arel::Nodes::Case.new.when(table[:identifier].in(role_class.protected_identifiers)).then(0).else(1)
    @page = Formable::Page.new(scope.order(protected_first, table[:name], table[:id]), page: params[:page], per: PER_PAGE)
    # Apply the page limit to roles before loading their permissions, groups and people.
    roles = role_class.where(id: @page.records.select(:id)).order(protected_first, table[:name], table[:id])
      .preload(:permissions, groups: members_association).to_a
    @cards = role_cards(roles)
  end

  def role_cards(roles)
    summaries = permissions_summaries(roles)
    readable = readable_group_ids
    roles.map do |role|
      audience = role_audience(role, readable)
      {
        id: role.id, name: role.name, url: roles_list_path(record: role.id, **list_query, **list_page),
        protected: role.protected_record?, summary: summaries[role.id], groups: audience[:groups].map { |group| group[:name] },
        hidden_groups: audience[:hidden], people: audience[:people].map { |user| { name: user.name } }
      }
    end
  end

  # One sentence per role: the first of the first block, with its reach unless it is the whole environment.
  def permissions_summaries(roles)
    roles.to_h do |role|
      block = permissions_summary(role.permissions).blocks.find { |item| item.sentences.any? }
      text = block && (block.reach == "*" ? block.sentences.first : "#{block.label}: #{block.sentences.first}")
      [ role.id, text ]
    end
  end

  # The groups the actor reads that carry the role, each with its people (by name), how many others
  # there are, and the people of those groups once each. A group the actor cannot read names no one.
  def role_audience(role, readable)
    groups = role.groups.select { |group| readable.include?(group.id) }.sort_by { |group| [ group.name, group.id ] }
    by_group = groups.map { |group| [ group, sorted_people(group.public_send(members_association).to_a) ] }
    {
      groups: by_group.map { |group, members| { name: group.name, people: members.map(&:name) } },
      hidden: role.groups.size - groups.size,
      people: sorted_people(by_group.flat_map(&:last).uniq)
    }
  end

  def sorted_people(users) = users.sort_by { |user| [ user.first_name, user.last_name, user.id ] }

  def load_panel
    role = find_role(:read, params[:record])
  rescue ActiveRecord::RecordNotFound
    @missing = true
  else
    load_sheet(role)
  end

  def load_sheet(role)
    preload_role(role)
    @role = role
    @summary = permissions_summary(role.permissions)
    @audience = role_audience(role, readable_group_ids)
    @outside = projects_without_access(@summary, role)
    @editable = permitted_roles?(:update)
    @deletable = permitted_roles?(:delete)
  end

  def load_editor(role, matrix: nil)
    load_sheet(role)
    @matrix = matrix || role.permission_matrix
    @locked = role_locked?(role)
    @projects = matrix_projects
    @tables = matrix_tables
  end

  def preload_role(role)
    ActiveRecord::Associations::Preloader.new(records: [ role ], associations: [ :permissions, { groups: members_association } ]).call
  end
end
