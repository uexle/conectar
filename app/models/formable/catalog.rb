class Formable::Catalog
  ENUM_COLORS = %w[ ghost info success warning error neutral primary ].freeze
  DIRECTIONS = %w[ asc desc ].freeze

  attr_reader :model, :types, :search, :equals, :filters, :sorts, :default_sort, :default_dir, :includes

  def initialize(model:, search:, filters:, sorts:, default_sort:, default_dir:, includes:, equals: [], types: {})
    @model = model
    @types = normalize_types(types)
    @search = search
    @equals = equals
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

  def active_filters(filter)
    return {} unless filter.respond_to?(:each_pair)

    filter.each_pair.with_object({}) do |(attribute, values), active|
      allowed = filters[attribute.to_s] or next
      chosen = Array(values).map(&:to_s) & allowed
      active[attribute.to_s] = chosen if chosen.any?
    end
  end

  def rule_for(column)
    types[column.to_s]
  end

  # The same query read strictly, for the API (#542): { parameter => [ error, accepted values ] } for
  # what `apply` would ignore. Blank `q`, `filter`, `sort` and `dir` are no query, as in `apply`.
  def query_errors(q: nil, filter: nil, sort: nil, dir: nil)
    errors = {}
    errors["q"] = [ :single ] if list?(q)
    { "sort" => [ sort, sorts ], "dir" => [ dir, DIRECTIONS ] }.each do |name, (value, accepted)|
      if list?(value)
        errors[name] = [ :single ]
      elsif value.present? && !accepted.include?(value.to_s)
        errors[name] = [ :inclusion, accepted ]
      end
    end
    errors.merge(filter_errors(filter))
  end

  private
  def list?(value) = value.is_a?(Array) || value.respond_to?(:each_pair)

  def filter_errors(filter)
    return {} if filter.blank?
    return { "filter" => [ :filter_format ] } unless filter.respond_to?(:each_pair)

    filter.each_pair.with_object({}) do |(attribute, values), errors|
      name = "filter[#{attribute}]"
      accepted = filters[attribute.to_s]
      if accepted.nil?
        errors[name] = [ :not_filterable ]
      elsif values.respond_to?(:each_pair) || Array(values).any? { |value| list?(value) }
        errors[name] = [ :filter_format ]
      elsif (Array(values).map(&:to_s) - accepted).any?
        errors[name] = [ :inclusion, accepted ]
      end
    end
  end
  def normalize_types(types)
    types.to_h.stringify_keys.to_h { |column, spec| [ column, normalize_type(spec, column) ] }
  end

  def normalize_type(spec, column)
    spec = { kind: spec } unless spec.is_a?(Hash)
    spec = spec.to_h.symbolize_keys
    kind = spec[:kind].to_s
    rule = {
      column: (spec[:column] || column).to_s,
      identifier: (spec[:identifier] || spec[:column] || column).to_s,
      kind:,
      cardinality: spec[:cardinality]&.to_s,
      related_model_id: spec[:related_model_id],
      junction_model_id: spec[:junction_model_id]
    }
    if kind == "enumeration"
      colors = (spec[:enum_colors] || spec[:colors] || {}).to_h.stringify_keys.transform_values(&:to_s)
      rule[:enum_values] = Array(spec[:enum_values] || spec[:values]).map(&:to_s)
      rule[:enum_colors] = colors.transform_values { |color| ENUM_COLORS.include?(color) ? color : "ghost" }
    end
    rule.compact
  end

  def apply_search(scope, q)
    q = q.to_s.strip
    return scope if q.blank?

    table = model.quoted_table_name
    connection = model.connection
    clauses = []
    binds = []
    if search.present?
      pattern = "%#{model.sanitize_sql_like(q)}%"
      search.each do |column|
        clauses << "#{table}.#{connection.quote_column_name(column)} LIKE ? ESCAPE '\\'"
        binds << pattern
      end
    end
    if equals.present? && q.match?(/\A-?\d+\z/)
      equals.each do |column|
        clauses << "#{table}.#{connection.quote_column_name(column)} = ?"
        binds << q.to_i
      end
    end
    return scope if clauses.empty?

    scope.where(clauses.join(" OR "), *binds)
  end

  # `filter=value` filters the first attribute; `filter[attribute][]=value` any of them, values of one
  # attribute OR'ed and attributes AND'ed. Unknown attributes and values are ignored.
  def apply_filter(scope, filter)
    return scope if filter.blank? || filter_attribute.blank?
    return active_filters(filter).reduce(scope) { |filtered, (attribute, values)| filtered.where(attribute => values) } if filter.respond_to?(:each_pair)
    return scope unless filter_values.include?(filter.to_s)

    scope.where(filter_attribute => filter)
  end

  def apply_sort(scope, sort, dir)
    column = sorts.include?(sort.to_s) ? sort.to_s : default_sort
    direction = (DIRECTIONS.include?(dir.to_s) ? dir.to_s : default_dir) == "desc" ? :desc : :asc
    scope.order(column => direction, id: direction)
  end
end
