class StaffGroupsController < StaffController
  include Formable::Screen

  require_permission "groups"

  def index
    @listing = groups_listing
  end

  def show
    group = Platform::Group.find(params[:id])
    show_record group,
      edit_path: (edit_staff_group_path(group) if permitted_groups?(:update)),
      destroy_path: (staff_group_path(group) if permitted_groups?(:delete) && !group.protected_record?),
      update_path: staff_group_path(group)
  end

  def edit
    group = Platform::Group.find(params[:id])
    assign_choice_chips(group)
    edit_record group,
      show_path: staff_group_path(group),
      update_path: staff_group_path(group)
  end

  def update
    @group = Platform::Group.find(params[:id])

    ok = true
    ActiveRecord::Base.transaction do
      if group_params.present?
        ok = @group.update(group_params)
      end
      if ok && params.key?(:member_ids)
        ok = @group.replace_members!(params[:member_ids], actor: current_platform_user)
        if ok && params.key?(:role_ids)
          ok = @group.replace_roles!(params[:role_ids], actor: current_platform_user)
        end
      end
      raise ActiveRecord::Rollback unless ok
    end

    if ok
      if formable_modal_submission?
        toast_updated!(now: true)
        current_platform_user.reload # the update may change the actor's own access; the listing checks it again
        @listing = groups_listing
        render "formable/refresh_listing", formats: [ :turbo_stream ], locals: { listing: @listing }
      else
        toast_updated!
        redirect_to staff_group_path(@group)
      end
    elsif formable_modal?
      edit_record @group,
        show_path: staff_group_path(@group),
        update_path: staff_group_path(@group),
        status: :unprocessable_entity
    else
      assign_choice_chips(@group)
      edit_record @group,
        show_path: staff_group_path(@group),
        update_path: staff_group_path(@group),
        status: :unprocessable_entity
    end
  end

  def destroy
    @group = Platform::Group.find(params[:id])
    if @group.destroy
      toast_deleted!
      redirect_to staff_groups_path
    else
      toast_alert!(@group.errors.full_messages)
      redirect_to staff_group_path(@group)
    end
  end

  def member_choices
    Platform::Group.find(params[:id])
    scope = if current_platform_user.allow?(:platform_users, :read)
      Platform::User.all
    else
      Platform::User.none
    end
    @choices = scope.matching_choices(
      q: params[:q],
      exclude_ids: params[:exclude_ids],
      order: [ :first_name, :last_name, :id ]
    )
    render_choice_results
  end

  def role_choices
    Platform::Group.find(params[:id])
    return head :not_found unless current_platform_user.allow?(:roles, :read)

    @choices = Platform::Role.all.matching_choices(
      q: params[:q],
      exclude_ids: params[:exclude_ids],
      order: [ :name, :id ]
    )
    render_choice_results
  end

  def create
    @group = Platform::Group.new(created_group_params)
    if @group.save
      if formable_modal_submission?
        toast_created!(now: true)
        @listing = groups_listing
        render "formable/refresh_listing", formats: [ :turbo_stream ], locals: { listing: @listing }
      else
        toast_created!
        redirect_to staff_group_path(@group)
      end
    else
      @formable = Formable::Form.new(@group, mode: :new, surface: :modal, create_path: staff_groups_path)
      render partial: "formable/modal", status: :unprocessable_entity, locals: { formable: @formable }
    end
  end

  private
  def groups_listing
    Formable::Table.for(
      Platform::Group.all,
      params,
      id: "staff-groups",
      create_path: (staff_groups_path if permitted_groups?(:create) && Platform::Group.created_with?),
      show_path: (->(group) { staff_group_path(group) } if permitted_groups?(:read)),
      edit_path: (->(group) { edit_staff_group_path(group) } if permitted_groups?(:update)),
      destroy_path: (->(group) { staff_group_path(group) unless group.protected_record? } if permitted_groups?(:delete))
    )
  end

  def group_params
    return {} unless params[:platform_group]

    params.expect(platform_group: Platform::Group.editable_attribute_names.map(&:to_sym))
  end

  def created_group_params
    params.expect(platform_group: Platform::Group.created_with_attribute_names.map(&:to_sym))
  end

  def permitted_groups?(action)
    current_platform_user.allow?(:groups, action)
  end

  def assign_choice_chips(group)
    @member_items = group.platform_users.order(:first_name, :last_name).map { |user|
      { id: user.id, label: user.name }
    }
    @role_items = group.roles.order(:name).map { |role| { id: role.id, label: role.name } }
  end

  def render_choice_results
    render partial: "formable/choice_results", layout: false, locals: { choices: @choices }
  end
end
