module Formable::Queryable
  extend ActiveSupport::Concern

  included do
    class_attribute :listing_catalog, instance_accessor: false
  end

  class_methods do
    def listed_by(columns: [], **query)
      self.listing_catalog = build_listing_catalog(columns:, **query)
    end

    # Only the query (search, filters, sort, includes): the screen that lists decides the columns.
    def queried_by(**query)
      self.listing_catalog = build_listing_catalog(columns: [], **query)
    end

    def catalog_rule_for(name)
      listing_catalog&.rule_for(name)
    end

    def listing(q: nil, filter: nil, sort: nil, dir: nil)
      listing_catalog.apply(all, q:, filter:, sort:, dir:)
    end

    def matching_choices(q: nil, exclude_ids: [], order: :id, limit: Organizations::Model::Entry::CHOICE_LIMIT)
      scope = all
      excluded = Array(exclude_ids).filter_map { |value| Integer(value, exception: false) }
      scope = scope.where.not(id: excluded) if excluded.any?
      scope = match_choice_query(scope, q)
      scope.order(order).limit(limit)
    end

    private
    def build_listing_catalog(columns:, types: {}, search: [], equals: [], filters: {}, sorts: [], default_sort: nil, default_dir: "asc", includes: [])
      sort_names = Array(sorts).map(&:to_s)
      Formable::Catalog.new(
        model: self,
        columns: Array(columns).map(&:to_s),
        types:,
        search: Array(search).map(&:to_s),
        equals: Array(equals).map(&:to_s),
        filters: filters.stringify_keys.transform_values { |values| Array(values).map(&:to_s) },
        sorts: sort_names,
        default_sort: (default_sort || sort_names.first).to_s,
        default_dir: default_dir.to_s == "desc" ? "desc" : "asc",
        includes: Array(includes)
      )
    end

    def match_choice_query(scope, q)
      q = q.to_s.strip
      return scope if q.blank?

      table = quoted_table_name
      clauses = []
      binds = []
      if q.match?(/\A\d+\z/)
        clauses << "#{table}.#{connection.quote_column_name("id")} = ?"
        binds << q.to_i
      end
      Array(listing_catalog&.search).each do |column|
        clauses << "#{table}.#{connection.quote_column_name(column)} LIKE ? ESCAPE '\\'"
        binds << "%#{sanitize_sql_like(q)}%"
      end
      return scope.none if clauses.empty?

      scope.where(clauses.join(" OR "), *binds)
    end
  end
end
