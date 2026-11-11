# A band over a collection: the search first (instant: the form submits as you type), the active
# filters as chips that remove themselves, "Add filter" (a dashed pill) with every value of every attribute that filters (a
# value toggles: OR inside an attribute, AND across them), the way back to the default view and, on
# the right, the block's content (the collection's actions, such as "New record").
# `listing` is a Formable::Listing; `path` is the collection's; `url` maps query changes to a path;
# `labels` names the attributes.
class Collection::Toolbar < ViewComponent::Base
  # The height of the search, so chips, this and the field line up.
  ADD_FILTER = "inline-flex h-8 shrink-0 cursor-pointer items-center gap-1 rounded-full border border-dashed border-ui-border-strong " \
               "px-3 font-ui text-ui-cell text-ui-text-2 transition-colors duration-[120ms] ease-ui hover:bg-ui-muted hover:text-ui-text " \
               "#{Ui::Base::FOCUS_RING} #{Ui::Base::TOUCH_TARGET} #{Ui::Base::TOUCH_PADDING}"

  def initialize(listing:, path:, url:, labels:, search_label:)
    @listing = listing
    @path = path
    @url = url
    @labels = labels
    @search_label = search_label
  end

  private

  def filters = @listing.filters

  def attribute_label(attribute) = @labels[attribute] || attribute.humanize

  def value_label(attribute, value) = @listing.label(attribute, value).to_s

  def chip_text(attribute, values)
    "#{attribute_label(attribute)}: #{values.map { |value| value_label(attribute, value) }.join(", ")}"
  end

  def without(attribute) = filter_url(filters.except(attribute))

  def toggle_url(attribute, value)
    values = Array(filters[attribute])
    values = values.include?(value) ? values - [ value ] : values + [ value ]
    filter_url(filters.merge(attribute => values).reject { |_, chosen| chosen.empty? })
  end

  def filter_url(chosen) = @url.call(filter: chosen.presence, page: nil)

  def reset_url = @url.call(q: nil, filter: nil, sort: nil, dir: nil, page: nil)

  def hidden_query
    fields = filters.flat_map { |attribute, values| values.map { |value| hidden_field_tag("filter[#{attribute}][]", value, id: nil) } }
    fields << hidden_field_tag(:sort, @listing.sort_value, id: nil) if @listing.sort_value != @listing.catalog.default_sort
    fields << hidden_field_tag(:dir, @listing.dir_value, id: nil) if @listing.dir_value != @listing.catalog.default_dir
    safe_join(fields)
  end
end
