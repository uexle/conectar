# Scrollable checklist / read-only list for linking records (members, roles, …).
#
# +items+ are hashes or objects responding to +id+ / +label+ (and optional +path+).
# When +editable+, checked ids are posted under +param+ (array). Search is client-side.
class Formable::RelationList
  Item = Struct.new(:id, :label, :path, keyword_init: true)

  attr_reader :title, :items, :param, :selected_ids, :searchable, :editable, :empty

  def initialize(title:, items:, param: nil, selected_ids: [], searchable: false, editable: true, empty: nil)
    @title = title
    @items = Array(items).map { |item| coerce(item) }
    @param = param
    @selected_ids = Array(selected_ids).map(&:to_i)
    @searchable = searchable
    @editable = editable
    @empty = empty
  end

  def searchable? = searchable
  def editable? = editable
  def selected?(id) = selected_ids.include?(id.to_i)
  def empty_message = empty

  private
  def coerce(item)
    return item if item.is_a?(Item)

    if item.respond_to?(:to_hash) || item.is_a?(Hash)
      attrs = item.to_hash.symbolize_keys
      return Item.new(id: attrs[:id], label: attrs[:label], path: attrs[:path])
    end

    Item.new(
      id: item.id,
      label: item.try(:name) || item.try(:label) || item.to_s,
      path: item.try(:path)
    )
  end
end
