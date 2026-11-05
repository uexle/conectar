module GroupsHelper
  # The list's search as hidden fields, so a form in the panel brings the list back as it was.
  def groups_query_fields(query)
    safe_join(query.flat_map do |key, value|
      name = value.is_a?(Array) ? "#{key}[]" : key.to_s
      Array(value).map { |item| hidden_field_tag(name, item, id: nil) }
    end)
  end
end
