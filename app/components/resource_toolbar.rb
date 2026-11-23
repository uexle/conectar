# The band over a resource list (P3): the search first, the active filters as chips that remove
# themselves and "+ Filter" with every value; on the right the block's actions, the main one last.
# Counts belong in the footer; omit `count:` to avoid repeating them in the search/filter band.
# The optional count remains available for existing consumers. `path` is the list's; `query` the current one (search, filters,
# the open record), which the links keep; `filters`: [{ param:, label:, options: [[label, value]] }]
# (an option may add a third, secondary text shown on its right, as the project of a model),
# the chosen values read from `query[param]`; `labels:` names a chosen value that is not an option,
# and `clear:` the params a change of this filter drops. Search and filters travel in the query string, so the
# side panel and Back keep them. `note:` says, in the band, why an action is off.
class ResourceToolbar < ViewComponent::Base
  ADD_FILTER = Collection::Toolbar::ADD_FILTER

  def initialize(path:, query:, search_label:, count: nil, total: nil, filters: [], note: nil)
    @path = path
    @query = query.to_h.stringify_keys
    @search_label = search_label
    @count = count
    @total = total
    @filters = filters
    @note = note
  end

  private

  def chosen(filter) = Array(@query[filter[:param].to_s]).map(&:to_s)

  def active_filters = @filters.select { |filter| chosen(filter).any? }

  def chip_text(filter)
    labels = filter[:options].to_h { |label, value| [ value.to_s, label ] }.merge(filter.fetch(:labels, {}))
    "#{filter[:label]}: #{chosen(filter).map { |value| labels.fetch(value, value) }.join(", ")}"
  end

  # A filter change leaves the open record and the page: both may not be in the new list.
  def url_with(changes)
    query = @query.except("record", "page").merge(changes.stringify_keys).reject { |_, value| value.blank? }
    query.empty? ? @path : "#{@path}?#{query.to_query}"
  end

  def without(filter) = url_with({ filter[:param] => nil }.merge(Array(filter[:clear]).index_with { nil }))

  def toggle_url(filter, value)
    values = chosen(filter)
    values = values.include?(value.to_s) ? values - [ value.to_s ] : values + [ value.to_s ]
    url_with({ filter[:param] => values }.merge(Array(filter[:clear]).index_with { nil }))
  end

  def hidden_query
    filters = @filters.to_h { |filter| [ filter[:param].to_s, chosen(filter) ] }
    helpers.query_fields(filters.merge(@query.except("q", "record", "page", *filters.keys)))
  end

  def count? = !@count.nil?

  def count_text = t("resource_toolbar.count", count: number_with_delimiter(@count), total: number_with_delimiter(@total))
end
