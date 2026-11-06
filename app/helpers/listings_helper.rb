module ListingsHelper
  def listings_path_with(changes = {})
    query = request.query_parameters.merge(changes.stringify_keys)
    query.delete_if { |_key, value| value.blank? }
    query.delete("page") if query["page"].to_i <= 1
    path = listings_collection_path
    query.empty? ? path : "#{path}?#{query.to_query}"
  end

  def listings_collection_path
    url_for(request.path_parameters.except(:id, :format).merge(action: "index", only_path: true))
  end
end
