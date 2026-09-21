module ListingsHelper
  def listings_path_with(changes = {})
    query = request.query_parameters.merge(changes.stringify_keys)
    query.delete_if { |_key, value| value.blank? }
    query.delete("page") if query["page"].to_i <= 1
    query.empty? ? request.path : "#{request.path}?#{query.to_query}"
  end

  def listings_control_button_class(active:, square: false)
    if active
      [
        "btn btn-sm h-8 min-h-8 list-none font-normal [&::-webkit-details-marker]:hidden border-base-content bg-base-content text-base-100",
        (square ? "btn-square" : "gap-1.5 px-2")
      ].join(" ")
    else
      "input input-sm h-8 min-h-8 w-8 max-w-8 min-w-8 cursor-pointer justify-center px-0 list-none font-normal [&::-webkit-details-marker]:hidden"
    end
  end
end
