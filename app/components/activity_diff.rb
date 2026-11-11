# Recorded changes, shown as before/after or added/removed. No lookup of current data:
# names and identifiers must keep the meaning they had when the event was recorded.
class ActivityDiff < ViewComponent::Base
  def initialize(event:)
    @event = event
  end

  private

  def changes = @event.diff.presence || {}
  def set? = (changes.keys - %w[ added removed ]).empty?

  def value(value)
    case value
    when nil then "—"
    when Hash, Array then JSON.pretty_generate(value)
    else value.to_s
    end
  end

  def attribute_label(attribute)
    # Only model types from the two audit persistences can supply humanized attribute labels.
    owner = @event.auditable_type.to_s.safe_constantize if @event.auditable_type.to_s.match?(/\A(?:Platform|Organizations)::[A-Za-z]+\z/)
    owner.respond_to?(:human_attribute_name) ? owner.human_attribute_name(attribute) : attribute.humanize
  end

  def sides(change)
    change.is_a?(Array) && change.size == 2 ? change : [ nil, change ]
  end

  def set_value(item)
    return value(item) unless @event.action == "role.permissions_replaced" && item.is_a?(String)

    parts = item.match(/\A([^:]+):([^ \[]+)(?: \[([^\]]+)\])?(?: \(([^)]+)\))?\z/)
    return item unless parts

    resource, action, project, scope = parts.captures
    labels = [ t("access_summary.resources.#{resource}", default: resource),
               t("activity.permission_parts.#{action}", default: action) ]
    labels << t("activity.permission_project", identifier: project) if project
    labels << t("activity.permission_parts.#{scope}", default: scope) if scope
    tag.span(safe_join(labels, " "), class: "inline-flex flex-wrap gap-x-3")
  end
end
