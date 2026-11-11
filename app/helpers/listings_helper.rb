module ListingsHelper
  def listings_path_with(changes = {})
    query = request.query_parameters.merge(changes.stringify_keys)
    query.delete_if { |_key, value| value.blank? }
    query.delete("page") if query["page"].to_i <= 1
    path = listings_collection_path
    query.empty? ? path : "#{path}?#{query.to_query}"
  end

  # A query as hidden fields, so a form brings it back: arrays as `key[]`, hashes as `key[name]`.
  def query_fields(query, prefix = nil)
    safe_join(query.flat_map do |key, value|
      name = prefix ? "#{prefix}[#{key}]" : key.to_s
      case value
      when Hash then query_fields(value, name)
      when Array then value.map { |item| hidden_field_tag("#{name}[]", item, id: nil) }
      else hidden_field_tag(name, value, id: nil)
      end
    end)
  end

  def listings_collection_path
    url_for(request.path_parameters.except(:id, :format).merge(action: "index", only_path: true))
  end
end
