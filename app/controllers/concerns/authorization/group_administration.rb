# Group screens of staff and tenant (People and access): a card list with the group's sheet beside
# it (`?record=ID`), the same sheet on its own page, "new group" in a dialog and members/roles
# edited from the sheet. The controller says what is its host's: the class, the scopes, the paths
# and the `allow?` context.
module Authorization::GroupAdministration
  extend ActiveSupport::Concern
  include Authorization::PeopleArea

  CHOICE_LIMIT = 20
  PER_PAGE = 21

  included do
    helper_method :groups_list_path, :group_page_path, :group_edit_path, :group_member_choices_path,
      :group_role_choices_path, :role_page_path, :permitted_groups?, :list_query, :list_page, :people_roles_path,
      :people_environment, :people_host
    before_action :enforce_groups_access
  end

  def index
    load_list
    load_panel if params[:record].present?
    render "groups/index"
  end

  def show
    load_sheet(find_group(:read))
    render "groups/show"
  end

  def edit
    @group = find_group(:update)
    render "groups/edit"
  end

  def create
    @new_group = group_class.new(group_params)
    if @new_group.save
      toast_created!
      redirect_to groups_list_path(record: @new_group.id, **list_query)
    else
      load_list
      render "groups/index", status: :unprocessable_entity
    end
  end

  def update
    @group = find_group(:update)
    values = group_params
    ok = group_class.transaction do
      done = values.empty? || @group.update(values)
      done &&= replace_members(@group) if params.key?(:member_ids)
      done &&= replace_roles(@group) if params.key?(:role_ids)
      raise ActiveRecord::Rollback unless done

      true
    end

    if ok
      toast_updated!
      redirect_to return_path(@group)
    elsif values.key?(:name) && !panel?
      render "groups/edit", status: :unprocessable_entity
    else
      @open_dialog = :name if values.key?(:name)
      @blocked_section = :members if params.key?(:member_ids)
      @blocked_section = :roles if params.key?(:role_ids)
      load_list if panel?
      load_sheet(@group)
      render(panel? ? "groups/index" : "groups/show", status: :unprocessable_entity)
    end
  end

  def destroy
    @group = find_group(:delete)
    if @group.destroy
      toast_deleted!
      redirect_to groups_list_path
    else
      toast_alert!(@group.errors.full_messages)
      redirect_to group_page_path(@group)
    end
  end

  def member_choices
    find_group(:update)
    users = member_choice_scope.matching_choices(
      q: params[:q], exclude_ids: params[:exclude_ids], order: [ :first_name, :last_name, :id ], limit: CHOICE_LIMIT
    )
    render partial: "groups/member_choices", locals: { users: }, layout: false
  end

  def role_choices
    find_group(:update)
    raise ActiveRecord::RecordNotFound unless people_allowed?(:roles, :read)

    roles = role_choice_scope.matching_choices(
      q: params[:q], exclude_ids: params[:exclude_ids], order: [ :name, :id ], limit: CHOICE_LIMIT
    )
    render partial: "groups/role_choices", locals: { roles: }, layout: false
  end

  private
  def permitted_groups?(action) = people_allowed?(:groups, action)

  def panel? = params[:surface] == "panel"

  def list_query
    params.permit(:q).to_h.compact_blank.symbolize_keys
  end

  def list_page
    number = @page&.page.to_i
    number > 1 ? { page: number } : {}
  end

  def return_path(group) = panel? ? groups_list_path(record: group.id, **list_query, **list_page) : group_page_path(group)

  def group_params
    key = group_class.model_name.param_key
    return {} unless params[key]

    params.expect(key => [ :name ])
  end

  def enforce_groups_access
    action = Permission::ACTIONS.fetch(action_name)
    return if permission_user&.allow?(:groups, action, **administration_context)

    audit_denied_request("groups")
    raise ActiveRecord::RecordNotFound
  end

  def load_list
    @new_group ||= group_class.new
    scope = listed_groups
    scope = scope.listing(q: list_query[:q]).unscope(:order) if list_query[:q].present?
    table = group_class.arel_table
    # One JOIN so GET /groups stays under the tenant budget and does not grow with groups, members
    # or roles. The footer pages that payload in memory: LIMIT on the same JOIN would split it
    # (COUNT + id subquery) and break the cap of 10.
    loaded = scope.eager_load(*list_includes).order(table[:name], table[:id]).to_a
    @page = page_window(loaded, page: params[:page], per: PER_PAGE)
    @groups = @page.records
    @cards = @groups.map { |group| group_card(group) }
  end

  def page_window(records, page:, per:)
    total = records.size
    pages = [ (total.to_f / per).ceil, 1 ].max
    requested = page.to_i
    current = requested < 1 ? 1 : [ requested, pages ].min
    slice = records[((current - 1) * per), per] || []
    PageWindow.new(records: slice, page: current, per:, total:, pages:)
  end

  def group_card(group)
    members = group_members(group).sort_by { |user| [ user.first_name, user.last_name, user.id ] }
    roles = group.roles.sort_by(&:name)
    {
      id: group.id, name: group.name, url: groups_list_path(record: group.id, **list_query, **list_page),
      protected: group.protected_record?,
      members: members.map { |user| { name: user.name, first_name: user.first_name } },
      roles: roles.map(&:name)
    }
  end

  def load_panel
    group = find_group(:read, params[:record])
  rescue ActiveRecord::RecordNotFound
    @missing = true
  else
    load_sheet(group)
  end

  def load_sheet(group)
    @group = group
    preload_roles_with_permissions(group)
    roles = group.roles.to_a
    @summary = access_summary([ group ], readable: [ group.id ])
    members = group_members(group).sort_by { |user| [ user.first_name, user.last_name, user.id ] }
    @member_items = members.map { |user| [ user.name, user.id ] }
    sorted_roles = roles.sort_by(&:name)
    @protected_role_id = protected_role_id(group, sorted_roles)
    @fixed_role_name = sorted_roles.find { |role| role.id == @protected_role_id }&.name
    @role_items = sorted_roles.reject { |role| role.id == @protected_role_id }.map { |role| [ role.name, role.id ] }
    @manageable = permitted_groups?(:update) && group.manageable_by?(permission_user)
    @roles_readable = people_allowed?(:roles, :read)
    @deletion = deletion_state(group)
  end

  def protected_role_id(group, roles)
    identifier = group.class::PROTECTED_ROLES[group.identifier]
    roles.find { |role| role.identifier == identifier }&.id
  end

  def deletion_state(group)
    return unless permitted_groups?(:delete)
    return { allowed: true } unless group.protected_record?

    { allowed: false, reason: t("groups.delete.protected") }
  end

  def replace_members(group)
    group.replace_members!(params[:member_ids], actor: permission_user)
  end

  def replace_roles(group)
    group.replace_roles!(params[:role_ids], actor: permission_user)
  end

  def access_summary(groups, readable: nil)
    Authorization::AccessSummary.new(groups:, environment: people_environment, readable:, **summary_names)
  end

  def preload_roles_with_permissions(group)
    group.association(:roles).reset
    group.association(:group_roles).reset
    ActiveRecord::Associations::Preloader.new(records: [ group ], associations: { roles: :permissions }).call
  end

  PageWindow = Data.define(:records, :page, :per, :total, :pages) do
    def empty? = total.zero?
    def from = empty? ? 0 : ((page - 1) * per) + 1
    def to = [ page * per, total ].min
  end
end
