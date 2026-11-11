class ActivityDiffPreview < ViewComponent::Preview
  def default
    render ActivityDiff.new(event: Platform::AuditEvent.new(action: "user.updated", auditable_type: "Platform::User", diff: { "first_name" => [ "Ana", "Anna" ], "locale" => [ nil, "pt-BR" ], "password_digest" => "[FILTERED]" }))
  end

  def set
    render ActivityDiff.new(event: Platform::AuditEvent.new(action: "role.permissions_replaced", diff: { "added" => [ "emails:read" ], "removed" => [ "roles:read" ] }))
  end

  def empty = render ActivityDiff.new(event: Platform::AuditEvent.new)
end
