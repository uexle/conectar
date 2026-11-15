module RecordHistoryHelper
  # The people named in a page of `record.*` events, by id, in one query: each actor that is a person
  # and the owner ids in the diffs. These events keep no actor label (ADR 0005), so a name is the
  # person's current one; an id missing from the result is a person who was removed.
  def record_history_people(events)
    ids = events.flat_map do |event|
      owners = (event.diff || {}).dig("values", Organizations::RecordHistory::OWNER_KEY)
      [ (event.actor_id if event.actor_type == Organizations::User.name), *Array(owners) ]
    end
    ids = ids.grep(Integer).uniq
    ids.empty? ? {} : Organizations::User.where(id: ids).to_h { |user| [ user.id, user.name ] }
  end
end
