# People screens of staff and tenant (People and access): a reading list with the person's sheet
# beside it (`?record=ID`), the same sheet on its own page, "add a person" in a dialog and the
# person's groups edited from the sheet. The controller says what is its host's: the class, the
# scopes of people and groups, the paths, the permission resource and its `allow?` context.
module Authorization::PeopleAdministration
  extend ActiveSupport::Concern
  include Authorization::PeopleArea

  PER_PAGE = 50
  CHOICE_LIMIT = 20
  ENTRIES = %w[ email_code password ].freeze

  included do
    helper_method :people_list_path, :person_page_path, :person_edit_path, :people_group_choices_path,
      :people_access_preview_path, :people_roles_path, :people_environment, :people_host,
      :permitted_people?, :list_query, :email_code_available?, :plan_limit_reached?
  end

  def index
    load_list
    load_panel if params[:record].present?
    render "people/index"
  end

  def show
    load_sheet(find_person(:read))
    render "people/show"
  end

  def edit
    @person = find_person(:update)
    render "people/edit"
  end

  def create
    @new_person = person_class.new(create_params)
    entry = ENTRIES.include?(params[:entry]) && email_code_available? ? params[:entry] : "password"
    @new_person.password = @new_person.password_confirmation = nil if entry == "email_code"
    wanted = group_ids_param
    offered = offered_groups(without_default: true).index_by(&:id)

    saved = person_class.transaction do
      if entry == "password" && @new_person.password.blank?
        @new_person.validate
        @new_person.errors.add(:password, :blank)
      elsif wanted.any? { |id| !offered.key?(id) }
        @new_person.errors.add(:base, :escalation)
      elsif @new_person.save
        wanted.each do |id|
          next if offered[id].admit!(@new_person, actor: permission_user)

          @new_person.errors.add(:base, :escalation)
          break
        end
      end
      raise ActiveRecord::Rollback if @new_person.errors.any? || @new_person.new_record?

      true
    end

    if saved
      toast_created!
      redirect_to params[:continue] == "1" ? people_list_path(new: 1) : people_list_path(record: @new_person.id)
    else
      @new_entry = entry
      @new_group_items = wanted.filter_map { |id| offered[id] }.map { |group| [ group.name, group.id ] }
      load_list
      render "people/index", status: :unprocessable_entity
    end
  end

  def update
    @person = find_person(:update)
    values = update_params
    ok = person_class.transaction do
      done = values.empty? || @person.update(values)
      done &&= replace_groups(@person) if params.key?(:group_ids)
      raise ActiveRecord::Rollback unless done

      true
    end

    if ok
      toast_updated!
      redirect_to return_path(@person)
    elsif (values.key?(:first_name) || values.key?(:last_name)) && edit_page?
      render "people/edit", status: :unprocessable_entity
    else
      named = values.key?(:first_name) || values.key?(:last_name)
      toast_alert!(@person.errors.full_messages, now: true) unless values.key?(:password) || named
      @open_dialog = :password if values.key?(:password)
      @open_dialog = :name if named
      load_list if panel?
      load_sheet(@person)
      render(panel? ? "people/index" : "people/show", status: :unprocessable_entity)
    end
  end

  def destroy
    @person = find_person(:delete)
    if @person.remove(actor: permission_user)
      toast_deleted!
      redirect_to people_list_path
    else
      toast_alert!(@person.errors.full_messages)
      redirect_to person_page_path(@person)
    end
  end

  # Groups the sheet and the dialog offer (Ui::Combobox `src:`), at most 20.
  def group_choices
    groups = offered_groups(without_default: params[:without_default].present?, q: params[:q], exclude_ids: params[:exclude_ids])
    render partial: "people/group_choices", locals: { groups: groups.first(CHOICE_LIMIT) }, layout: false
  end

  # What the person in the dialog will do: the default group plus the chosen ones the actor may give.
  def access_preview
    offered = offered_groups(without_default: true)
    chosen = offered.select { |group| group_ids_param.include?(group.id) }
    groups = [ group_class.default, *chosen ]
    summary = access_summary(group_class.where(id: groups.map(&:id)).includes(roles: :permissions), readable: readable_groups.pluck(:id))
    render partial: "people/access_preview", locals: { summary: }, layout: false
  end

  private
  def permitted_people?(action) = people_allowed?(people_resource, action)

  def panel? = params[:surface] == "panel"
  # The form of the edit page sends no surface; the sheet's forms send `panel` or `page`.
  def edit_page? = params[:surface].blank?

  # Entering with a code by email needs the mail to go out (ADR 0002).
  def email_code_available? = ApplicationMailer.configured?

  # Search and group filter: what the panel, its forms and closing it carry back to the list.
  def list_query
    params.permit(:q, group: []).to_h.compact_blank.symbolize_keys
  end

  def return_path(person)
    if panel?
      people_list_path(record: person.id, **list_query, **section_query)
    else
      person_page_path(person, **section_query)
    end
  end

  def group_ids_param
    Array(params[:group_ids]).map(&:to_i).reject(&:zero?).uniq
  end

  def create_params
    params.expect(person_class.model_name.param_key => %i[ first_name last_name email password password_confirmation ])
  end

  def update_params
    key = person_class.model_name.param_key
    return {} unless params[key]

    values = params.expect(key => %i[ first_name last_name password password_confirmation ])
    values[:password].blank? ? values.except(:password, :password_confirmation) : values
  end

  # The list: the people the actor reads, by search and by group (only groups the actor reads), a
  # page of them with their groups, and when each last showed up. The query count does not grow
  # with the rows.
  def load_list
    @new_person ||= person_class.new
    @readable_groups = readable_groups.order(:name).pluck(:id, :name)
    readable_ids = @readable_groups.map(&:first)
    scope = people_scope(:read)
    filtered = list_query[:q].present? ? scope.listing(q: list_query[:q]).unscope(:order) : scope
    chosen = Array(list_query[:group]).map(&:to_i) & readable_ids
    if chosen.any?
      memberships = person_class.reflect_on_association(:memberships)
      filtered = filtered.where(id: memberships.klass.where(group_id: chosen).select(memberships.foreign_key))
    end
    @page = Formable::Page.new(filtered.order(:first_name, :last_name, :id), page: params[:page], per: PER_PAGE)
    people = @page.records.includes(:groups, *list_includes).to_a
    seen = person_class.last_seen_at_by_id(people.map(&:id))
    @rows = people.map { |person| person_row(person, readable_ids, seen[person.id]) }
    @group_filter = { param: :group, label: t("people.columns.groups"), options: @readable_groups.map { |id, name| [ name, id.to_s ] } }
  end

  def person_row(person, readable_ids, seen_at)
    method = person.sign_in_method(email_code: email_code_available?)
    actions = [ { label: t("people.actions.open"), href: people_list_path(record: person.id, **list_query), frame: RecordPanel::FRAME } ]
    actions << { label: t("people.actions.edit"), href: people_list_path(record: person.id, edit: 1, **list_query), frame: RecordPanel::FRAME } if permitted_people?(:update)
    if permitted_people?(:delete) && person.removable?(actor: permission_user)
      actions << { label: t("people.actions.remove"), href: person_page_path(person), method: :delete, tone: :danger,
                   confirm: t("people.remove.confirm", name: person.name) }
    end
    {
      id: person.id, label: person.name, url: people_list_path(record: person.id, **list_query), actions:,
      cells: {
        person: { name: person.name, detail: person.email },
        groups: person.groups.select { |group| readable_ids.include?(group.id) }.map(&:name).sort,
        entry: { tone: method == :unverified_email ? :warning : :success, text: t("people.entry.#{method}") },
        last_access: helpers.last_access_label(seen_at)
      }
    }
  end

  def load_panel
    person = find_person(:read, params[:record])
  rescue ActiveRecord::RecordNotFound
    @missing = true
  else
    load_sheet(person)
    @open_dialog = :name if params[:edit].present? && permitted_people?(:update)
  end

  # The sheet: what the person can do, their groups (those the actor reads, and those the actor may
  # change), how they enter and whether they can be removed.
  def load_sheet(person)
    @person = person
    readable = readable_groups.pluck(:id)
    groups = person.groups.includes(roles: :permissions).to_a
    @summary = access_summary(groups, readable:)
    @groups_readable = people_allowed?(:groups, :read)
    offered_ids = offered_groups.map(&:id)
    @group_items = groups.select { |group| offered_ids.include?(group.id) }.sort_by(&:name).map { |group| [ group.name, group.id ] }
    @fixed_groups = groups.select { |group| readable.include?(group.id) && offered_ids.exclude?(group.id) }.map(&:name).sort
    @removal = removal_state(person)
  end

  def removal_state(person)
    return unless permitted_people?(:delete)
    return { allowed: true } if person.removable?(actor: permission_user)

    { allowed: false, reason: t("people.remove.blocked.#{person.id == permission_user.id ? :self : removal_blocker}") }
  end

  # Groups the actor may put a person in or take one out of: groups they update whose roles they
  # cover (covered_by?), as the group screen asks.
  def offered_groups(without_default: false, q: nil, exclude_ids: nil)
    scope = updatable_groups
    scope = scope.where.not(identifier: group_class::DEFAULT_IDENTIFIER) if without_default
    scope = scope.matching_choices(q:, exclude_ids:, order: [ :name, :id ], limit: nil) if q || exclude_ids
    scope.includes(roles: :permissions).order(:name, :id).select { |group| group.manageable_by?(permission_user) }
  end

  # Changes only the groups the actor may change: an id outside them that the person is not in is
  # refused whole. Each changed group records its own event, through the group's own rule.
  def replace_groups(person)
    wanted = group_ids_param
    offered = offered_groups
    current = person.groups.pluck(:id)
    if (wanted - current - offered.map(&:id)).any?
      person.errors.add(:base, :escalation)
      return false
    end

    key = person_class.reflect_on_association(:memberships).foreign_key
    offered.select { |group| wanted.include?(group.id) != current.include?(group.id) }.all? do |group|
      members = group.memberships.pluck(key)
      members = wanted.include?(group.id) ? members | [ person.id ] : members - [ person.id ]
      group.replace_members!(members, actor: permission_user) || person.errors.merge!(group.errors).then { false }
    end
  end

  # `groups` come with `roles: :permissions` loaded.
  def access_summary(groups, readable: nil)
    Authorization::AccessSummary.new(groups:, environment: people_environment, readable:, **summary_names)
  end
end
