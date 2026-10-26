class Tenant::ModelsController < TenantController
  include Formable::Screen
  include Organizations::ProductScope

  require_permission "schema"
  before_action :set_schema_model, except: %i[ index create ]

  def index
    @listing = models_listing
  end

  def show
    prepare_editor
  end

  def create
    @model = @project.models.new(created_model_params)
    if @model.save
      if formable_modal_submission?
        toast_created!(now: true)
        @listing = models_listing
        render "formable/refresh_listing", formats: [ :turbo_stream ], locals: { listing: @listing }
      else
        toast_created!
        redirect_to tenant_model_path(@project, @model)
      end
    else
      @formable = Formable::Form.new(@model, mode: :new, surface: :modal, create_path: tenant_models_path(@project))
      render partial: "formable/modal", status: :unprocessable_entity, locals: { formable: @formable }
    end
  end

  def update
    if @model.update(editable_model_params)
      toast_updated!
      redirect_to tenant_model_path(@project, @model)
    else
      prepare_editor
      render :show, status: :unprocessable_entity
    end
  end

  def destroy
    if @model.remove
      toast_deleted!
      redirect_to tenant_models_path(@project)
    else
      toast_alert!(@model.errors.full_messages)
      redirect_to tenant_model_path(@project, @model)
    end
  end

  private
  def models_listing
    Formable::Table.for(
      @project.models,
      params,
      id: "tenant-models",
      create_path: (tenant_models_path(@project) if permitted_schema?(:create)),
      show_path: (->(model) { tenant_model_path(@project, model) } if permitted_schema?(:read)),
      destroy_path: (->(model) { tenant_model_path(@project, model) if model.published_at.blank? } if permitted_schema?(:delete))
    )
  end

  def created_model_params
    params.expect(organizations_model: Organizations::Model.created_with_attribute_names.map(&:to_sym))
  end

  def editable_model_params
    params.expect(organizations_model: Organizations::Model.editable_attribute_names.map(&:to_sym))
  end

  def permitted_schema?(action)
    current_tenant_user.allow?(:schema, action, project: @project.identifier)
  end
end
