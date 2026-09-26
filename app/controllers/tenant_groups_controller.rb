class TenantGroupsController < TenantController
  include Formable::Screen

  require_permission "access"

  def index
    @listing = groups_listing
  end

  def show
    group = Organizations::Group.find(params[:id])
    show_record group,
      edit_path: (edit_tenant_group_path(id: group.id) if permitted_access?(:update) && !group.protected_record?),
      destroy_path: (tenant_group_path(id: group.id) if permitted_access?(:delete) && !group.protected_record?),
      update_path: tenant_group_path(id: group.id)
    @user_choices = Organizations::User.order(:first_name, :last_name)
    @role_choices = Organizations::Role.order(:identifier)
  end

  def edit
    group = Organizations::Group.find(params[:id])
    return render "forbidden", status: :forbidden if group.protected_record?

    edit_record group,
      show_path: tenant_group_path(id: group.id),
      update_path: tenant_group_path(id: group.id),
      destroy_path: (tenant_group_path(id: group.id) if permitted_access?(:delete))
  end

  def update
    @group = Organizations::Group.find(params[:id])
    return render "forbidden", status: :forbidden if @group.protected_record? && group_params.key?(:identifier)

    ok = true
    ActiveRecord::Base.transaction do
      if group_params.present? && !@group.protected_record?
        ok = @group.update(group_params)
      end
      if ok && params[:links_editor].present?
        ok = @group.replace_members!(params[:member_ids])
        ok &&= @group.replace_roles!(params[:role_ids], actor: current_tenant_user)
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
      @user_choices = Organizations::User.order(:first_name, :last_name)
      @role_choices = Organizations::Role.order(:identifier)
      show_record @group,
        edit_path: (edit_tenant_group_path(id: @group.id) if !@group.protected_record?),
        destroy_path: (tenant_group_path(id: @group.id) if permitted_access?(:delete) && !@group.protected_record?),
        update_path: tenant_group_path(id: @group.id)
      render :show, status: :unprocessable_entity
    end
  end

  def destroy
    @group = Organizations::Group.find(params[:id])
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
      Organizations::Group.all,
      params,
      id: "tenant-groups",
      create_path: (tenant_groups_path if permitted_access?(:create) && Organizations::Group.created_with?),
      show_path: (->(group) { tenant_group_path(id: group.id) } if permitted_access?(:read)),
      edit_path: (->(group) { edit_tenant_group_path(id: group.id) unless group.protected_record? } if permitted_access?(:update)),
      destroy_path: (->(group) { tenant_group_path(id: group.id) unless group.protected_record? } if permitted_access?(:delete))
    )
  end

  def group_params
    return {} unless params[:organizations_group]

    params.expect(organizations_group: Organizations::Group.editable_attribute_names.map(&:to_sym))
  end

  def created_group_params
    params.expect(organizations_group: Organizations::Group.created_with_attribute_names.map(&:to_sym))
  end

  def permitted_access?(action)
    current_tenant_user.allow?(:access, action)
  end
end
