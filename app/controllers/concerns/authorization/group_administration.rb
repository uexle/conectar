# Group screens of staff and tenant. The controller says what is its persistence's: the class, how
# a group is found for an action, the listed scope, the paths, the choice scopes and the
# `allow?` context.
module Authorization::GroupAdministration
  extend ActiveSupport::Concern

  included do
    include Formable::Screen

    require_permission "groups"
  end

  def index
    @listing = groups_listing
  end

  def show
    group = find_group(:read)
    show_record group,
      edit_path: (edit_group_path_for(group) if permitted_groups?(:update)),
      destroy_path: (group_path_for(group) if permitted_groups?(:delete) && !group.protected_record?),
      update_path: group_path_for(group)
  end

  def edit
    group = find_group(:update)
    assign_choice_chips(group)
    edit_record group,
      show_path: group_path_for(group),
      update_path: group_path_for(group)
  end

  def update
    @group = find_group(:update)

    ok = true
    ActiveRecord::Base.transaction do
      if group_params.present?
        ok = @group.update(group_params)
      end
      if ok && params.key?(:member_ids)
        ok = @group.replace_members!(params[:member_ids], actor: permission_user)
        if ok && params.key?(:role_ids)
          ok = @group.replace_roles!(params[:role_ids], actor: permission_user)
        end
      end
      raise ActiveRecord::Rollback unless ok
    end

    if ok
      if formable_modal_submission?
        toast_updated!(now: true)
        permission_user.reload # the update may change the actor's own access; the listing checks it again
        @listing = groups_listing
        render "formable/refresh_listing", formats: [ :turbo_stream ], locals: { listing: @listing }
      else
        toast_updated!
        redirect_to group_path_for(@group)
      end
    elsif formable_modal?
      edit_record @group,
        show_path: group_path_for(@group),
        update_path: group_path_for(@group),
        status: :unprocessable_entity
    else
      assign_choice_chips(@group)
      edit_record @group,
        show_path: group_path_for(@group),
        update_path: group_path_for(@group),
        status: :unprocessable_entity
    end
  end

  def destroy
    @group = find_group(:delete)
    if @group.destroy
      toast_deleted!
      redirect_to groups_index_path
    else
      toast_alert!(@group.errors.full_messages)
      redirect_to group_path_for(@group)
    end
  end

  def member_choices
    find_group(:update)
    @choices = member_choice_scope.matching_choices(
      q: params[:q],
      exclude_ids: params[:exclude_ids],
      order: [ :first_name, :last_name, :id ]
    )
    render_choice_results
  end

  def role_choices
    find_group(:update)
    return head :not_found unless permission_user.allow?(:roles, :read, **administration_context)

    @choices = role_choice_scope.matching_choices(
      q: params[:q],
      exclude_ids: params[:exclude_ids],
      order: [ :name, :id ]
    )
    render_choice_results
  end

  def create
    @group = group_class.new(created_group_params)
    if @group.save
      if formable_modal_submission?
        toast_created!(now: true)
        @listing = groups_listing
        render "formable/refresh_listing", formats: [ :turbo_stream ], locals: { listing: @listing }
      else
        toast_created!
        redirect_to group_path_for(@group)
      end
    else
      @formable = Formable::Form.new(@group, mode: :new, surface: :modal, create_path: groups_index_path)
      render partial: "formable/modal", status: :unprocessable_entity, locals: { formable: @formable }
    end
  end

  private
  def groups_listing
    Formable::Table.for(
      listed_groups,
      params,
      id: controller_name.dasherize,
      create_path: (groups_index_path if permitted_groups?(:create) && group_class.created_with?),
      show_path: (->(group) { group_path_for(group) } if permitted_groups?(:read)),
      edit_path: (->(group) { edit_group_path_for(group) } if permitted_groups?(:update)),
      destroy_path: (->(group) { group_path_for(group) unless group.protected_record? } if permitted_groups?(:delete))
    )
  end

  def group_params
    key = group_class.model_name.param_key
    return {} unless params[key]

    params.expect(key => group_class.editable_attribute_names.map(&:to_sym))
  end

  def created_group_params
    params.expect(group_class.model_name.param_key => group_class.created_with_attribute_names.map(&:to_sym))
  end

  def permitted_groups?(action)
    permission_user.allow?(:groups, action, **administration_context)
  end

  def assign_choice_chips(group)
    @member_items = group_members(group).order(:first_name, :last_name).map { |user|
      { id: user.id, label: user.name }
    }
    @role_items = group.roles.order(:name).map { |role| { id: role.id, label: role.name } }
  end

  def render_choice_results
    render partial: "formable/choice_results", layout: false, locals: { choices: @choices }
  end
end
