class Formable::Catalog
  attr_reader :model, :columns, :search, :filters, :sorts, :default_sort, :default_dir, :includes

  def initialize(model:, columns:, search:, filters:, sorts:, default_sort:, default_dir:, includes:)
    @model = model
    @columns = columns
    @search = search
    @filters = filters
    @sorts = sorts
    @default_sort = default_sort
    @default_dir = default_dir
    @includes = includes
  end

  def apply(scope, q: nil, filter: nil, sort: nil, dir: nil)
    scope = scope.includes(*includes) if includes.present?
    scope = apply_search(scope, q)
    scope = apply_filter(scope, filter)
    apply_sort(scope, sort, dir)
  end

  def search? = search.present?
  def filter? = filters.present?
  def sort? = sorts.present?
  def filter_attribute = filters.keys.first
  def filter_values = filters[filter_attribute] || []

  private
  def apply_search(scope, q)
    return scope if q.blank? || search.empty?

    pattern = "%#{model.sanitize_sql_like(q.strip)}%"
    clauses = search.map { |column| "#{model.quoted_table_name}.#{model.connection.quote_column_name(column)} LIKE ?" }
    scope.where(clauses.join(" OR "), *Array.new(clauses.size, pattern))
  end

  def apply_filter(scope, filter)
    return scope if filter.blank? || filter_attribute.blank?
    return scope unless filter_values.include?(filter.to_s)

    scope.where(filter_attribute => filter)
  end

  def apply_sort(scope, sort, dir)
    column = sorts.include?(sort.to_s) ? sort.to_s : default_sort
    direction = dir.to_s == "desc" ? :desc : :asc
    scope.order(column => direction, id: :asc)
  end
end
