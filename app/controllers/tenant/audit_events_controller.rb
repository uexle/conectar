class Tenant::AuditEventsController < TenantController
  include Activity::Browsing

  # The record history (`record.*`) stays out of the Activity until it is read per record, with the
  # record's own permission (#494): out of the list, search, filters, count, `?record=` and `/audit/{id}`.
  HIDDEN_CATEGORIES = %w[ record ].freeze

  require_permission "audit"

  private
  def activity_kind = :audit
  def activity_scope = Organizations::AuditEvent.where.not(category: HIDDEN_CATEGORIES)
  def activity_categories = super - HIDDEN_CATEGORIES
  def activity_host = :tenant
end
