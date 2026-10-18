class StaffUsersController < StaffController
  include Formable::Screen

  require_permission "platform_users"

  def index
    @listing = users_listing
  end

  def show
    user = Platform::User.find(params[:id])
    @user_groups = visible_group_items(user)
    show_record user,
      edit_path: (edit_staff_user_path(user) if permitted_users?(:update)),
      destroy_path: (staff_user_path(user) if permitted_users?(:delete) && user.removable?(actor: current_platform_user)),
      update_path: staff_user_path(user)
  end

  def edit
    user = Platform::User.find(params[:id])
    edit_record user,
      show_path: staff_user_path(user),
      update_path: staff_user_path(user)
  end

  def update
    @user = Platform::User.find(params[:id])
    if @user.update(update_user_params)
      if formable_modal_submission?
        toast_updated!(now: true)
        @listing = users_listing
        render "formable/refresh_listing", formats: [ :turbo_stream ], locals: { listing: @listing }
      else
        toast_updated!
        redirect_to staff_user_path(@user)
      end
    else
      edit_record @user,
        show_path: staff_user_path(@user),
        update_path: staff_user_path(@user),
        status: :unprocessable_entity
    end
  end

  def destroy
    @user = Platform::User.find(params[:id])
    if @user.remove(actor: current_platform_user)
      toast_deleted!
      redirect_to staff_users_path
    else
      toast_alert!(@user.errors.full_messages)
      redirect_to staff_user_path(@user)
    end
  end

  def create
    @user = Platform::User.new(create_user_params)
    if @user.save
      if formable_modal_submission?
        toast_created!(now: true)
        @listing = users_listing
        render "formable/refresh_listing", formats: [ :turbo_stream ], locals: { listing: @listing }
      else
        toast_created!
        redirect_to staff_user_path(@user)
      end
    else
      @formable = Formable::Form.new(@user, mode: :new, surface: :modal, create_path: staff_users_path)
      render partial: "formable/modal", status: :unprocessable_entity, locals: { formable: @formable }
    end
  end

  private
  def users_listing
    Formable::Table.for(
      Platform::User,
      params,
      id: "staff-users",
      create_path: (staff_users_path if permitted_users?(:create) && Platform::User.created_with?),
      show_path: (->(user) { staff_user_path(user) } if permitted_users?(:read)),
      edit_path: (->(user) { edit_staff_user_path(user) } if permitted_users?(:update)),
      destroy_path: (->(user) { staff_user_path(user) if user.removable?(actor: current_platform_user) } if permitted_users?(:delete))
    )
  end

  def create_user_params
    params.expect(platform_user: Platform::User.created_with_attribute_names.map(&:to_sym))
  end

  def update_user_params
    values = params.expect(platform_user: Platform::User.editable_attribute_names.map(&:to_sym))
    return values unless values[:password].blank?

    values.except(:password, :password_confirmation)
  end

  def permitted_users?(action)
    current_platform_user.allow?(:platform_users, action)
  end

  def visible_group_items(user)
    return unless current_platform_user.allow?(:groups, :read)

    user.groups.order(:name).map { |group|
      { id: group.id, label: group.name, path: staff_group_path(group) }
    }
  end
end
