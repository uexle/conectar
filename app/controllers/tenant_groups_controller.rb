class TenantGroupsController < TenantController
  include Formable::Screen

  require_permission "groups"

  def index
    @listing = groups_listing
  end

  def show
    group = visible_group(:read)
    show_record group,
      edit_path: (edit_tenant_group_path(id: group.id) if permitted_groups?(:update)),
      destroy_path: (tenant_group_path(id: group.id) if permitted_groups?(:delete) && !group.protected_record?),
      update_path: tenant_group_path(id: group.id)
  end

  def edit
    group = visible_group(:update)
    assign_choice_chips(group)
    edit_record group,
      show_path: tenant_group_path(id: group.id),
      update_path: tenant_group_path(id: group.id)
  end

  def update
    @group = visible_group(:update)

    ok = true
    ActiveRecord::Base.transaction do
      if group_params.present?
        ok = @group.update(group_params)
      end
      if ok && params.key?(:member_ids)
        ok = @group.replace_members!(params[:member_ids], actor: current_tenant_user)
        if ok && params.key?(:role_ids)
          ok = @group.replace_roles!(params[:role_ids], actor: current_tenant_user)
        end
      end
      raise ActiveRecord::Rollback unless ok
    end

    if ok
      if formable_modal_submission?
        toast_updated!(now: true)
        current_tenant_user.reload # the update may change the actor's own access; the listing checks it again
        @listing = groups_listing
        render "formable/refresh_listing", formats: [ :turbo_stream ], locals: { listing: @listing }
      else
        toast_updated!
        redirect_to tenant_group_path(id: @group.id)
      end
    elsif formable_modal?
      edit_record @group,
        show_path: tenant_group_path(id: @group.id),
        update_path: tenant_group_path(id: @group.id),
        status: :unprocessable_entity
    else
      assign_choice_chips(@group)
      edit_record @group,
        show_path: tenant_group_path(id: @group.id),
        update_path: tenant_group_path(id: @group.id),
        status: :unprocessable_entity
    end
  end

  def destroy
    @group = visible_group(:delete)
    if @group.destroy
      toast_deleted!
      redirect_to tenant_groups_path
    else
      toast_alert!(@group.errors.full_messages)
      redirect_to tenant_group_path(id: @group.id)
    end
  end

  def member_choices
    visible_group(:update)
    @choices = Organizations::User.visible_to(current_tenant_user, action: :read).matching_choices(
      q: params[:q],
      exclude_ids: params[:exclude_ids],
      order: [ :first_name, :last_name, :id ]
    )
    render_choice_results
  end

  def role_choices
    visible_group(:update)
    return head :not_found unless current_tenant_user.allow?(:roles, :read, scope: :own)

    @choices = Organizations::Role.visible_to(current_tenant_user, action: :read).matching_choices(
      q: params[:q],
      exclude_ids: params[:exclude_ids],
      order: [ :name, :id ]
    )
    render_choice_results
  end

  def create
    @group = Organizations::Group.new(created_group_params)
    if @group.save
      if formable_modal_submission?
        toast_created!(now: true)
        @listing = groups_listing
        render "formable/refresh_listing", formats: [ :turbo_stream ], locals: { listing: @listing }
      else
        toast_created!
        redirect_to tenant_group_path(id: @group.id)
      end
    else
      @formable = Formable::Form.new(@group, mode: :new, surface: :modal, create_path: tenant_groups_path)
      render partial: "formable/modal", status: :unprocessable_entity, locals: { formable: @formable }
    end
  end

  private
  def groups_listing
    Formable::Table.for(
      Organizations::Group.visible_to(current_tenant_user, action: :read),
      params,
      id: "tenant-groups",
      create_path: (tenant_groups_path if permitted_groups?(:create) && Organizations::Group.created_with?),
      show_path: (->(group) { tenant_group_path(id: group.id) } if permitted_groups?(:read)),
      edit_path: (->(group) { edit_tenant_group_path(id: group.id) } if permitted_groups?(:update)),
      destroy_path: (->(group) { tenant_group_path(id: group.id) unless group.protected_record? } if permitted_groups?(:delete))
    )
  end

  def group_params
    return {} unless params[:organizations_group]

    params.expect(organizations_group: Organizations::Group.editable_attribute_names.map(&:to_sym))
  end

  def created_group_params
    params.expect(organizations_group: Organizations::Group.created_with_attribute_names.map(&:to_sym))
  end

  def permitted_groups?(action)
    current_tenant_user.allow?(:groups, action, scope: :own)
  end

  def visible_group(action)
    Organizations::Group.visible_to(current_tenant_user, action:).find(params[:id])
  end

  def assign_choice_chips(group)
    @member_items = group.organizations_users.order(:first_name, :last_name).map { |user|
      { id: user.id, label: user.name }
    }
    @role_items = group.roles.order(:name).map { |role| { id: role.id, label: role.name } }
  end

  def render_choice_results
    render partial: "formable/choice_results", layout: false, locals: { choices: @choices }
  end
end
