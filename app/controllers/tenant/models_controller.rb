class Tenant::ModelsController < TenantController
  include Organizations::ProductScope

  require_permission "schema"
  before_action :set_schema_model, except: %i[ index create ]

  def index
    @schema_models = schema_models
    @model = @project.models.new
  end

  def show
    prepare_editor
  end

  def create
    @model = @project.models.new(created_model_params)
    if @model.save
      toast_created!
      redirect_to tenant_model_path(@project, @model)
    else
      @schema_models = schema_models
      render :index, status: :unprocessable_entity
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
  def created_model_params
    params.expect(organizations_model: Organizations::Model.created_with_attribute_names.map(&:to_sym))
  end

  def editable_model_params
    params.expect(organizations_model: Organizations::Model.editable_attribute_names.map(&:to_sym))
  end
end
