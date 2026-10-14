module ListingsHelper
  def listings_path_with(changes = {})
    query = request.query_parameters.merge(changes.stringify_keys)
    query.delete_if { |_key, value| value.blank? }
    query.delete("page") if query["page"].to_i <= 1
    query.delete("formable_surface")
    path = listings_collection_path
    query.empty? ? path : "#{path}?#{query.to_query}"
  end

  def listings_collection_path
    url_for(request.path_parameters.except(:id, :format).merge(action: "index", only_path: true))
  end

  def listings_control_button_class(active:, square: false)
    shared = "box-border inline-flex h-8 min-h-8 max-h-8 items-center leading-none overflow-hidden list-none font-normal shadow-none border-base-content/20 hover:border-base-content/20 hover:shadow-none hover:brightness-90"
    sizing = square ? "w-8 min-w-8 justify-center p-0" : "gap-1.5 px-2"
    fill = if active
      "bg-base-100 text-base-content"
    else
      "bg-base-200 text-base-content"
    end
    "btn btn-sm #{shared} #{sizing} #{fill}"
  end

  def listings_new_button_class
    "btn btn-sm h-8 min-h-8 shrink-0 gap-1.5 font-normal border-base-content/20 bg-base-100 text-base-content shadow-none hover:border-base-content/20 hover:bg-base-100 hover:brightness-90 hover:shadow-none"
  end

  def listings_row_class(clickable: false)
    [
      "bg-base-100",
      "hover:bg-[color-mix(in_oklab,var(--color-base-content)_5%,var(--color-base-100))]",
      ("cursor-pointer" if clickable)
    ].compact.join(" ")
  end

  def listings_row_action_class
    "btn btn-square btn-sm h-8 min-h-8 font-normal shadow-none border-base-content/20 bg-base-200! text-base-content/40 hover:border-base-content/20 hover:bg-base-content/15! hover:text-base-content! hover:shadow-none"
  end

  def listings_menu_item_class(active)
    "bg-base-content/10" if active
  end

  def listings_page_button_class(current: false, disabled: false)
    shared = "btn btn-sm relative box-border h-8 max-h-8 min-h-8 overflow-hidden rounded-none font-normal shadow-none border-base-content/20 hover:border-base-content/20 hover:shadow-none active:translate-y-0 focus-visible:outline-offset-[-2px] first:rounded-s-field last:rounded-e-field [&:not(:first-child)]:-ml-px"
    fill = if current
      "bg-base-content text-base-100 hover:bg-base-content hover:text-base-100"
    else
      "bg-base-100 text-base-content hover:z-1 hover:bg-base-200 hover:text-base-content"
    end
    disabled_cls = "pointer-events-none opacity-50" if disabled
    "#{shared} #{fill} #{disabled_cls}".squish
  end
end
