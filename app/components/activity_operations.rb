# Schema operations a publication applied (`model.published`), read back as past-tense sentences.
# The event keeps only types, identifiers and the names of the time; an unknown or incomplete item
# falls back to a generic sentence instead of breaking the sheet. Older events have no list.
class ActivityOperations < ViewComponent::Base
  ATTRIBUTE_TYPES = %w[ add_column add_file drop_not_null drop_unique_index create_unique_index ].freeze
  KEY_TYPES = %w[ create_unique_key drop_unique_key ].freeze

  def initialize(event:)
    @event = event
  end

  def render? = @event.action == "model.published" && operations.is_a?(Array)

  def operations
    metadata = @event.metadata
    metadata["operations"] if metadata.is_a?(Hash)
  end

  private

  def sentence(item)
    item = item.is_a?(Hash) ? item.stringify_keys : {}
    known_sentence(item) || t("activity.operations.generic", type: item["type"].to_s.humanize.presence || "—")
  end

  def known_sentence(item)
    type = item["type"].to_s
    case type
    when "create_table"
      t("activity.operations.create_table", count: item["attributes"].size) if item["attributes"].is_a?(Array)
    when "add_owner_column"
      t("activity.operations.add_owner_column")
    when "require_attribute"
      name = label(item, item["attribute"])
      t("activity.operations.#{item['backfill'] == true ? 'require_attribute_backfill' : 'require_attribute'}", name:) if name
    when "publish_junction"
      name = label(item, item["model"])
      t("activity.operations.publish_junction", name:) if name
    when *ATTRIBUTE_TYPES
      name = label(item, item["attribute"])
      t("activity.operations.#{type}", name:) if name
    when *KEY_TYPES
      name = label(item, (Array(item["attributes"]).join(" + ") if item["attributes"].is_a?(Array)))
      t("activity.operations.#{type}", name:) if name
    end
  end

  # The name recorded at the time; without one, the identifier.
  def label(item, identifier) = item["name"].to_s.presence || identifier.to_s.presence
end
