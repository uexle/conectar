# The query state of a collection: search, filters, sort and page, read from the params and applied
# through the model's catalog (`queried_by`). The screen that lists decides columns and actions.
class Formable::Listing
  def self.for(model, params)
    relation = model.all
    klass = relation.klass
    catalog = klass.listing_catalog
    raise ArgumentError, "#{klass} is missing queried_by" unless catalog

    query = params.respond_to?(:permit) ? params.permit(:q, :filter, :sort, :dir, :page, filter: {}) : params
    query = query.to_h.with_indifferent_access
    scope = catalog.apply(relation, q: query[:q], filter: query[:filter], sort: query[:sort], dir: query[:dir])
    new(catalog:, page: Formable::Page.new(scope, page: query[:page]), params: query)
  end

  attr_reader :catalog, :page

  def initialize(catalog:, page:, params:)
    @catalog = catalog
    @page = page
    @params = params
  end

  def records = page.records
  def search? = catalog.search?
  def filter? = catalog.filter?
  def q = @params[:q].to_s.presence

  # `filter[attribute][]=value`: { "attribute" => [ "value", … ] }, only what the catalog knows.
  def filters = catalog.active_filters(@params[:filter])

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

  # The query the listing applies, as the API reads it (#542: `filter[attribute][]`, never `filter=value`):
  # no page, no attribute or value the catalog ignores, sort and dir only away from the default. The
  # API's answer to it is the same records in the same order.
  def query
    filter = filter_active? ? { catalog.filter_attribute => [ filter_value ] } : filters
    { "q" => q, "filter" => filter.presence, "sort" => (sort_value if sort_active?), "dir" => (dir_value if sort_active?) }.compact
  end

  # The label of a filter value: `listings.catalogs.<model>.<attribute>.<value>`, else the attribute kind's.
  def label(attribute, value)
    I18n.t("listings.catalogs.#{catalog.model.model_name.i18n_key}.#{attribute}.#{value}", default: kind_label(attribute, value))
  end

  private
  def filter_value = (@params[:filter].to_s.presence unless @params[:filter].respond_to?(:each_pair))

  def kind_label(attribute, value)
    rule = catalog.rule_for(attribute)
    return value.to_s unless rule

    Organizations::AttributeKind.fetch(rule[:kind]).filter_label(value)
  end
end
