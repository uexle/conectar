class TenantModelUniqueKeysController < TenantController
  include Organizations::ProductScope

  require_permission "schema"
  before_action :set_schema_model

  def create
    @unique_key = @model.unique_keys.new(unique_key_params)
    if @unique_key.save
      toast_created!
      redirect_to tenant_model_path(@project, @model)
    else
      prepare_editor
      render "tenant_models/show", status: :unprocessable_entity
    end
  end

  def update
    @unique_key = @model.unique_keys.find(params[:id])
    if @unique_key.update(unique_key_params)
      toast_updated!
      redirect_to tenant_model_path(@project, @model)
    else
      prepare_editor
      render "tenant_models/show", status: :unprocessable_entity
    end
  end

  def destroy
    @unique_key = @model.unique_keys.find(params[:id])
    if @unique_key.remove
      toast_deleted!
    else
      toast_alert!(@unique_key.errors.full_messages)
    end
    redirect_to tenant_model_path(@project, @model)
  end

  private
  def unique_key_params
    params.require(:organizations_model_unique_key).permit(attribute_ids: [])
  end
end
