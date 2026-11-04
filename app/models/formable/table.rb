class Formable::Table
  def self.for(model, params, id: nil, create_path: nil, new_path: nil, show_path: nil, edit_path: nil, destroy_path: nil)
    relation = model.all
    klass = relation.klass
    catalog = klass.listing_catalog
    raise ArgumentError, "#{klass} is missing listed_by" unless catalog

    query = params.respond_to?(:permit) ? params.permit(:q, :filter, :sort, :dir, :page, filter: {}) : params
    query = query.to_h.with_indifferent_access
    scope = catalog.apply(relation, q: query[:q], filter: query[:filter], sort: query[:sort], dir: query[:dir])
    new(
      catalog:,
      page: Formable::Page.new(scope, page: query[:page]),
      params: query,
      id: id || klass.model_name.plural,
      create_path:,
      new_path:,
      show_path:,
      edit_path:,
      destroy_path:
    )
  end

  attr_reader :catalog, :page, :id, :create_path, :new_path, :show_path, :edit_path, :destroy_path

  def initialize(catalog:, page:, params:, id:, create_path:, show_path:, edit_path:, destroy_path:, new_path: nil)
    @catalog = catalog
    @page = page
    @params = params
    @id = id
    @create_path = create_path
    @new_path = new_path
    @show_path = show_path
    @edit_path = edit_path
    @destroy_path = destroy_path
  end

  def records = page.records
  def search? = catalog.search?
  def filter? = catalog.filter?
  def sort? = catalog.sort?
  def create? = create_path.present? && catalog.model.created_with?
  def page_new? = new_path.present?
  def new? = page_new? || create?
  def show? = show_path.present?
  def row_actions? = edit_path.present? || destroy_path.present?

  def row_action_urls(record)
    (@row_action_urls ||= {})[record] ||= {
      edit: edit_path&.call(record).presence,
      destroy: destroy_path&.call(record).presence
    }
  end

  def row_actions_visible?
    records.any? { |record| row_action_urls(record).values.any? }
  end
  def toolbar? = search? || filter? || sort? || new?
  def form_frame_id = "#{id}-form"
  def model_class = catalog.model
  def q = @params[:q].to_s.presence
  def filter_value = (@params[:filter].to_s.presence unless filters_hash?)

  # `filter[attribute][]=value`: { "attribute" => [ "value", … ] }, only what the catalog knows.
  def filters = catalog.active_filters(@params[:filter])

  def create_formable
    Formable::Form.new(model_class.new, mode: :new, surface: :modal, create_path:)
  end

  def sort_value
    sort = @params[:sort].to_s.presence
    catalog.sorts.include?(sort) ? sort : catalog.default_sort
  end

  def dir_value
    case @params[:dir].to_s
    when "desc" then "desc"
    when "asc" then "asc"
    else catalog.default_dir
    end
  end

  def filter_active?
    filter_value.present? && catalog.filter_values.include?(filter_value)
  end

  def sort_active?
    sort_value != catalog.default_sort || dir_value != catalog.default_dir
  end

  def resettable? = q.present? || filter_active? || filters.any? || sort_active?

  def filter_caption
    label(catalog.filter_attribute, filter_value) if filter_active?
  end

  def sort_caption
    column_label(sort_value) if sort_active?
  end

  def sort_icon
    return "arrows-down-up" unless sort_active?

    dir_value == "desc" ? "arrow-down" : "arrow-up"
  end

  def headers
    catalog.columns.map { |column| column_label(column) }
  end

  def column_label(column)
    I18n.t(
      "listings.catalogs.#{i18n_key}.columns.#{column}",
      default: catalog.model.human_attribute_name(column)
    )
  end

  def label(attribute, value)
    I18n.t(value_i18n_key(attribute, value), default: catalog_filter_fallback(attribute, value))
  end

  def cell(record, column)
    value = record.public_send(column)
    return if value.nil?

    if catalog_value?(column, value)
      label(column, value)
    elsif value.respond_to?(:name)
      value.name
    else
      value
    end
  end

  def filter_options
    catalog.filter_values.map { |value| { value:, label: label(catalog.filter_attribute, value) } }
  end

  def sort_options
    catalog.sorts.map { |column| { value: column, label: column_label(column) } }
  end

  private
  def filters_hash? = @params[:filter].respond_to?(:each_pair)

  def i18n_key = catalog.model.model_name.i18n_key

  def value_i18n_key(column, value)
    "listings.catalogs.#{i18n_key}.#{column}.#{value}"
  end

  def catalog_value?(column, value)
    case value
    when String, Symbol, TrueClass, FalseClass
      I18n.exists?(value_i18n_key(column, value))
    else
      false
    end
  end

  def catalog_filter_fallback(attribute, value)
    rule = catalog.rule_for(attribute)
    return value.to_s unless rule

    Organizations::AttributeKind.fetch(rule[:kind]).filter_label(value)
  end
end
