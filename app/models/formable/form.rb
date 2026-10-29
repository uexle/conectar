class Formable::Form
  attr_reader :record, :mode, :surface, :create_path, :update_path, :show_path, :edit_path, :destroy_path

  def initialize(record, mode:, surface: :page, create_path: nil, update_path: nil, show_path: nil, edit_path: nil, destroy_path: nil, cancel_path: nil)
    @record = record
    @mode = mode.to_sym
    @surface = surface.to_sym
    @create_path = create_path
    @update_path = update_path
    @show_path = show_path
    @edit_path = edit_path
    @destroy_path = destroy_path
    @cancel_path = cancel_path
  end

  def show? = mode == :show
  def edit? = mode == :edit
  def new? = mode == :new
  def modal? = surface == :modal
  def page? = surface == :page
  # A delete that goes to the trash has Undo, so its button asks for no confirmation.
  def discards? = record.respond_to?(:discard)

  def field_names
    return record.class.created_with_attribute_names if new?
    return record.class.show_attribute_names if show?

    (record.class.show_attribute_names + record.class.editable_attribute_names).uniq
  end

  def editable?(attribute)
    return true if new?
    return false unless edit?

    record.class.editable_attribute_names.include?(attribute.to_s)
  end

  def form_url
    new? ? create_path : update_path
  end

  def form_method
    new? ? :post : :patch
  end

  def cancel_path
    @cancel_path.presence || show_path
  end

  def title
    return I18n.t("listings.new") if new?
    return record.display_label if record.respond_to?(:display_label)

    "#{record.model_name.human} #{record.id}"
  end
end
