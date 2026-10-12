class Api::UsersController < Api::BaseController
  include Api::UserPayload

  before_action :enforce_users_permission

  def index
    page = paginated(user_scope)
    return if performed?

    users, meta = page
    render_data(users.preload(:groups).to_a.map { |user| serialized_user(user) }, meta: meta)
  end

  def show
    render_data(serialized_user(visible_user))
  end

  def create
    user = Organizations::User.new(create_params)
    if user.save
      render_data(serialized_user(user), status: :created)
    else
      render_model_failure(user)
    end
  end

  def update
    user = visible_user
    user.assign_attributes(update_params)
    if user.save
      render_data(serialized_user(user.reload))
    else
      render_model_failure(user)
    end
  end

  def destroy
    user = visible_user
    if user.remove(actor: Current.api_user)
      head :no_content
    else
      render_model_failure(user)
    end
  end

  private
  def enforce_users_permission
    return if Current.api_user.allow?(:users, Permission::ACTIONS.fetch(action_name), project: "*")

    render_forbidden
  end

  def user_scope
    Organizations::User.visible_to(Current.api_user, action: Permission::ACTIONS.fetch(action_name))
  end

  def visible_user
    user_scope.preload(:groups).find(params[:id])
  end

  def create_params
    require_data.permit(
      :first_name, :last_name, :email, :password, :password_confirmation
    )
  end

  def update_params
    slice_blank_password(
      require_data.permit(
        :first_name, :last_name, :email, :password, :password_confirmation
      ).to_h.symbolize_keys
    )
  end
end
