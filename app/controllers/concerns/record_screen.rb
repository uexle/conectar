module RecordScreen
  extend ActiveSupport::Concern

  included do
    helper_method :collection_path, :record_path, :edit_record_path, :screen_title, :screen_permission, :permission_user, :protected_screen_record?
  end

  class_methods do
    def screen(model, permission:)
      require_permission permission
      @screen_model = model
      @screen_permission = permission
    end

    def screen_model
      @screen_model
    end

    def screen_permission
      @screen_permission
    end
  end

  def index
    @listing = screen_listing
    render "record_screen/index"
  end

  def show
    @record = screen_model.find(params[:id])
    render "record_screen/show"
  end

  def create
    @record = screen_model.new(screen_params)
    if @record.save
      redirect_to record_path(@record)
    else
      @listing = screen_listing
      render "record_screen/index", status: :unprocessable_entity
    end
  end

  def edit
    @record = screen_model.find(params[:id])
    return redirect_to record_path(@record) if protected_screen_record?(@record)

    render "record_screen/edit"
  end

  def update
    @record = screen_model.find(params[:id])
    if @record.update(screen_params)
      redirect_to record_path(@record)
    else
      render "record_screen/edit", status: :unprocessable_entity
    end
  end

  def destroy
    @record = screen_model.find(params[:id])
    if @record.destroy
      redirect_to collection_path
    else
      redirect_to record_path(@record), alert: @record.errors.full_messages
    end
  end

  private
  def screen_title
    t("record_screen.#{screen_model.model_name.i18n_key}")
  end

  def screen_model
    self.class.screen_model
  end

  def screen_permission
    self.class.screen_permission
  end

  def screen_listing
    Listings::Table.for(
      screen_model,
      params,
      id: screen_model.model_name.plural.tr("/", "-"),
      create_path: (collection_path if permission_user.allow?(screen_permission, :create)),
      modal_record: @record,
      show_path: (->(record) { record_path(record) } if permission_user.allow?(screen_permission, :read)),
      edit_path: (->(record) { edit_record_path(record) unless protected_screen_record?(record) } if permission_user.allow?(screen_permission, :update)),
      destroy_path: (->(record) { record_path(record) unless protected_screen_record?(record) } if permission_user.allow?(screen_permission, :delete))
    )
  end

  def screen_params
    params.expect(screen_model.model_name.param_key => screen_model.modal_fields)
  end

  def protected_screen_record?(record)
    record.respond_to?(:protected_record?) && record.protected_record?
  end
end
