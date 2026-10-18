class TenantUsersController < TenantController
  include Formable::Screen

  require_permission "users"

  def index
    @listing = users_listing
  end

  def show
    user = visible_user(:read)
    @user_groups = visible_group_items(user)
    show_record user,
      edit_path: (edit_tenant_user_path(id: user.id) if permitted_users?(:update)),
      destroy_path: (tenant_user_path(id: user.id) if permitted_users?(:delete) && user.removable?(actor: current_tenant_user)),
      update_path: tenant_user_path(id: user.id)
  end

  def edit
    user = visible_user(:update)
    edit_record user,
      show_path: tenant_user_path(id: user.id),
      update_path: tenant_user_path(id: user.id)
  end

  def update
    @user = visible_user(:update)
    if @user.update(update_user_params)
      if formable_modal_submission?
        toast_updated!(now: true)
        @listing = users_listing
        render "formable/refresh_listing", formats: [ :turbo_stream ], locals: { listing: @listing }
      else
        toast_updated!
        redirect_to tenant_user_path(id: @user.id)
      end
    else
      edit_record @user,
        show_path: tenant_user_path(id: @user.id),
        update_path: tenant_user_path(id: @user.id),
        status: :unprocessable_entity
    end
  end

  def destroy
    @user = visible_user(:delete)
    if @user.remove(actor: current_tenant_user)
      toast_deleted!
      redirect_to tenant_users_path
    else
      toast_alert!(@user.errors.full_messages)
      redirect_to tenant_user_path(id: @user.id)
    end
  end

  def create
    @user = Organizations::User.new(create_user_params)
    if @user.save
      if formable_modal_submission?
        toast_created!(now: true)
        @listing = users_listing
        render "formable/refresh_listing", formats: [ :turbo_stream ], locals: { listing: @listing }
      else
        toast_created!
        redirect_to tenant_user_path(id: @user.id)
      end
    else
      @formable = Formable::Form.new(@user, mode: :new, surface: :modal, create_path: tenant_users_path)
      render partial: "formable/modal", status: :unprocessable_entity, locals: { formable: @formable }
    end
  end

  private
  def users_listing
    Formable::Table.for(
      Organizations::User.visible_to(current_tenant_user, action: :read),
      params,
      id: "tenant-users",
      create_path: (tenant_users_path if permitted_users?(:create) && Organizations::User.created_with? && !Organizations::User.plan_limit_reached?),
      show_path: (->(user) { tenant_user_path(id: user.id) } if permitted_users?(:read)),
      edit_path: (->(user) { edit_tenant_user_path(id: user.id) } if permitted_users?(:update)),
      destroy_path: (->(user) { tenant_user_path(id: user.id) if user.removable?(actor: current_tenant_user) } if permitted_users?(:delete))
    )
  end

  def create_user_params
    params.expect(organizations_user: Organizations::User.created_with_attribute_names.map(&:to_sym))
  end

  def update_user_params
    values = params.expect(organizations_user: Organizations::User.editable_attribute_names.map(&:to_sym))
    return values unless values[:password].blank?

    values.except(:password, :password_confirmation)
  end

  def permitted_users?(action)
    current_tenant_user.allow?(:users, action, scope: :own)
  end

  def visible_user(action)
    Organizations::User.visible_to(current_tenant_user, action:).find(params[:id])
  end

  def visible_group_items(user)
    return unless current_tenant_user.allow?(:groups, :read, scope: :own)

    user.groups.where(id: Organizations::Group.visible_to(current_tenant_user, action: :read)).order(:name).map { |group|
      { id: group.id, label: group.name, path: tenant_group_path(id: group.id) }
    }
  end
end
