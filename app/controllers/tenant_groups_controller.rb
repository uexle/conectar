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
    assign_link_choices(group)
    edit_record group,
      show_path: tenant_group_path(id: group.id),
      update_path: tenant_group_path(id: group.id),
      destroy_path: (tenant_group_path(id: group.id) if permitted_groups?(:delete) && !group.protected_record?)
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
        @listing = groups_listing
        render "formable/refresh_listing", formats: [ :turbo_stream ], locals: { listing: @listing }
      else
        redirect_to tenant_group_path(id: @group.id)
      end
    elsif formable_modal?
      edit_record @group,
        show_path: tenant_group_path(id: @group.id),
        update_path: tenant_group_path(id: @group.id),
        status: :unprocessable_entity
    else
      assign_link_choices(@group)
      edit_record @group,
        show_path: tenant_group_path(id: @group.id),
        update_path: tenant_group_path(id: @group.id),
        status: :unprocessable_entity
    end
  end

  def destroy
    @group = visible_group(:delete)
    if @group.destroy
      redirect_to tenant_groups_path
    else
      redirect_to tenant_group_path(id: @group.id), alert: @group.errors.full_messages
    end
  end

  def create
    @group = Organizations::Group.new(created_group_params)
    if @group.save
      if formable_modal_submission?
        @listing = groups_listing
        render "formable/refresh_listing", formats: [ :turbo_stream ], locals: { listing: @listing }
      else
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

  def assign_link_choices(group)
    @user_choices = member_choices_for(group)
    @role_choices = role_choices_for(group)
  end

  def member_choices_for(group)
    ids = Organizations::User.visible_to(current_tenant_user, action: :read).pluck(:id)
    ids |= Array(group.organizations_user_ids)
    Organizations::User.where(id: ids).order(:first_name, :last_name)
  end

  def role_choices_for(group)
    ids = Organizations::Role.visible_to(current_tenant_user, action: :read).pluck(:id)
    ids |= Array(group.role_ids)
    Organizations::Role.where(id: ids).order(:name)
  end
end
