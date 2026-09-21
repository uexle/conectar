module ListingsHelper
  def listings_path_with(changes = {})
    query = request.query_parameters.merge(changes.stringify_keys)
    query.delete_if { |_key, value| value.blank? }
    query.delete("page") if query["page"].to_i <= 1
    query.empty? ? request.path : "#{request.path}?#{query.to_query}"
  end

  def listings_control_button_class(active:, square: false)
    shared = "box-border inline-flex h-8 min-h-8 max-h-8 items-center leading-none overflow-hidden list-none font-normal [&::-webkit-details-marker]:hidden"
    if active
      [
        "btn btn-sm #{shared} border-base-content bg-base-content text-base-100",
        (square ? "w-8 min-w-8 justify-center p-0" : "gap-1.5 px-2")
      ].join(" ")
    else
      "input input-sm #{shared} w-8 max-w-8 min-w-8 cursor-pointer justify-center px-0"
    end
  end
end
