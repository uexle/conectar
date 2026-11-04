module PeopleHelper
  # When a person last showed up, read at a glance: "now", "12 min ago", "3 h ago" the same day,
  # "yesterday", then the date. Nil: never signed in.
  def last_access_label(time, now: Time.current)
    return t("people.last_access.never") if time.nil?

    minutes = ((now - time) / 60).floor
    return t("people.last_access.now") if minutes < 1
    return t("people.last_access.minutes", count: minutes) if minutes < 60
    return t("people.last_access.hours", count: minutes / 60) if time.to_date == now.to_date
    return t("people.last_access.yesterday") if time.to_date == now.to_date.yesterday

    l(time.to_date)
  end

  # The list's search and filter as hidden fields, so a form in the panel brings the list back as it was.
  def people_query_fields(query)
    safe_join(query.flat_map do |key, value|
      name = value.is_a?(Array) ? "#{key}[]" : key.to_s
      Array(value).map { |item| hidden_field_tag(name, item, id: nil) }
    end)
  end
end
