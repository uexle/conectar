module RecordsHelper
  # A record's name in breadcrumbs, titles and choices: its own label, else "<Model> <id>".
  def record_label(record)
    return record.display_label if record.respond_to?(:display_label)

    [ record.model_name.human, record.id ].compact.join(" ")
  end
end
