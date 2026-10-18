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

  def listings_cell(listing, record, column)
    rule = listings_rule_for(listing, column)
    return listing.cell(record, column) unless rule

    case rule[:kind]
    when "text"
      text = record_display(record, column, rule:)
      return text if text == "—"

      tag.span(text, class: "line-clamp-2 max-w-48 whitespace-normal wrap-break-word", title: text)
    when "boolean"
      value = record.public_send(column)
      return "—" if value.nil?

      listing.respond_to?(:label) ? listing.label(column, value.to_s) : record_display(record, column, rule:)
    when "enumeration"
      raw = record.public_send(column)
      return "—" if raw.nil? || raw.to_s.strip.empty?

      text = listing.respond_to?(:label) ? listing.label(column, raw.to_s) : raw.to_s
      enum_badge(text, rule.dig(:enum_colors, raw.to_s))
    when "file"
      listings_file_cell(record, column)
    when "relation"
      return listings_link_count(listing, record, rule) if rule[:cardinality] == "n_to_n"

      record_display(record, column, rule:)
    else
      record_display(record, column, rule:)
    end
  end

  def listings_emphasis_class
    "text-sm font-bold uppercase"
  end

  def enum_badge(text, color)
    tag.span(text, class: "badge badge-sm font-normal whitespace-nowrap #{enum_badge_class(color)}")
  end

  def enum_badge_class(color)
    case color.to_s
    when "info" then "badge-soft badge-info"
    when "success" then "badge-soft badge-success"
    when "warning" then "badge-soft badge-warning"
    when "error" then "badge-soft badge-error"
    when "neutral" then "badge-soft badge-neutral"
    when "primary" then "badge-soft badge-primary"
    else "badge-ghost"
    end
  end

  def listings_header_class
    "border-b border-base-content/20 bg-base-200 #{listings_emphasis_class} text-base-content"
  end

  def listings_actions_header_class
    "#{listings_header_class} sticky right-0 z-10 w-0 whitespace-nowrap"
  end

  def listings_actions_cell_class
    "sticky right-0 z-10 w-0 whitespace-nowrap bg-inherit"
  end

  def listings_cell_class(listing, column)
    return listings_emphasis_class if column.to_s == "id"

    rule = listings_rule_for(listing, column)
    return if rule.blank?

    case rule[:kind]
    when "integer", "decimal"
      "text-end tabular-nums"
    when "text"
      "max-w-48 whitespace-normal"
    when "relation"
      "text-end tabular-nums" if rule[:cardinality] == "n_to_n"
    end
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

  private
  def listings_rule_for(listing, column)
    listing.try(:catalog)&.rule_for(column) ||
      listing.model_class.try(:catalog_rule_for, column) ||
      listing.model_class.try(:link_rules)&.find { |rule| rule[:identifier] == column.to_s }
  end

  def listings_link_count(listing, record, rule)
    cache = (@listings_link_counts ||= {})
    key = [ listing.object_id, rule[:identifier] ]
    cache[key] ||= record.class.link_counts_for(listing.records, rule, actor: current_tenant_user)
    cache[key][record.id].to_i
  end
end
