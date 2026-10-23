module AuditHelper
  # `[:set, { added:, removed: }]` para operações que trocam um conjunto; `[:attributes, rows]`
  # para create/update/destroy de uma linha. Sem diff, `[nil, nil]`.
  def audit_diff(event)
    diff = event.diff
    return [ nil, nil ] if diff.blank?

    if (diff.keys - %w[ added removed ]).empty?
      [ :set, diff.symbolize_keys.select { |_side, values| values.present? } ]
    else
      owner = event.auditable_type.to_s.safe_constantize
      rows = diff.map do |attribute, (from, to)|
        { label: owner&.human_attribute_name(attribute) || attribute.humanize, from: audit_value(from), to: audit_value(to) }
      end
      [ :attributes, rows ]
    end
  end

  private
  def audit_value(value)
    value.nil? ? "—" : value.to_s
  end
end
