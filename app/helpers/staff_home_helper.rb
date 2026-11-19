module StaffHomeHelper
  def staff_home_feed(events)
    events.map do |event|
      { at: event.created_at, text: activity_sentence(event), actor: (activity_actor(event) unless event.actor_label.blank? || event.actor_label == "system"),
        href: staff_audit_events_path(record: event.id), source: event.source,
        outcome: (t("activity.outcomes.#{event.outcome}") unless event.outcome == "success"), tone: activity_tone(event.outcome) }
    end
  end
end
