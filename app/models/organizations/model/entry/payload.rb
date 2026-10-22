# O corpo de um create/update (formulário ou JSON) vira valores, anexos e ligações N:N, gravados
# numa transação.
module Organizations::Model::Entry::Payload
  extend ActiveSupport::Concern

  class_methods do
    def extract_payload(raw)
      payload = raw.to_h.stringify_keys
      files = {}
      file_param_names.each do |name|
        files[name] = payload.delete(name) if payload.key?(name)
      end
      links = {}
      extras = []
      link_rules.each do |rule|
        ident = rule[:identifier]
        ids_key = "#{ident}_ids"
        add_key = "#{ident}_add_ids"
        remove_key = "#{ident}_remove_ids"
        if junction_has_extras?(rule)
          extras << rule if payload.key?(ids_key) || payload.key?(add_key) || payload.key?(remove_key)
          payload.delete(ids_key)
          payload.delete(add_key)
          payload.delete(remove_key)
          next
        end

        if payload.key?(ids_key)
          links[rule] = { replace: payload.delete(ids_key) }
        else
          changes = {}
          changes[:add] = payload.delete(add_key) if payload.key?(add_key)
          changes[:remove] = payload.delete(remove_key) if payload.key?(remove_key)
          links[rule] = changes if changes.any?
        end
      end
      [ payload, files, links, extras ]
    end
  end

  def persist_payload(raw, actor:, create:, relations: :silent, values: :form)
    payload, files, links, extras = self.class.extract_payload(raw)
    if extras.any? && relations == :strict
      extras.each { |rule| errors.add(:base, :invalid) }
      return false
    end
    return false unless assign_writable(payload, actor:, relations:, values:, defaults: create)

    assign_owner(actor) if create
    return false unless attach_files(files, json: values == :json)

    persisted = false
    self.class.transaction do
      saved = save
      saved = apply_links(links, actor:) if saved
      raise ActiveRecord::Rollback unless saved

      persisted = saved
    end
    persisted
  rescue ActiveRecord::RecordNotUnique => error
    add_unique_violation(error)
    false
  end

  private
  def assign_writable(payload, actor:, relations:, values:, defaults: false)
    payload = payload.stringify_keys
    %w[ id owned_by_id created_at updated_at ].each { |key| payload.delete(key) }

    attrs = {}
    self.class.catalog_rules.each do |rule|
      next if rule[:kind] == "file"

      key = writable_key(payload, rule)
      unless key
        attrs[rule[:column]] = rule[:default] if defaults && rule[:default]
        next
      end

      value = payload[key]
      if values == :json
        value = cast_json_value(rule, value)
        return false if errors.any?
      end

      if self.class.relation_param_names.include?(rule[:column])
        if value.nil? || value == ""
          attrs[rule[:column]] = nil
        elsif self.class.allows_relation_id?(rule, value, actor:, record: self)
          attrs[rule[:column]] = value
        elsif relations == :strict
          errors.add(rule[:column], :invalid)
          return false
        end
      else
        attrs[rule[:column]] = blank_as_null(rule, value)
      end
    end
    assign_attributes(attrs)
    errors.empty?
  end

  # Em campo único o vazio é NULL: o índice do banco não distingue `''` de outro `''` e a validação
  # da aplicação ignora o vazio, então os dois têm de concordar.
  def blank_as_null(rule, value)
    rule[:unique] && value == "" ? nil : value
  end

  def writable_key(payload, rule)
    ident = rule[:identifier].to_s
    column = rule[:column].to_s
    if payload.key?(ident)
      ident
    elsif payload.key?(column)
      column
    end
  end

  def cast_json_value(rule, value)
    return nil if value.nil? || (value == "" && !rule[:required])
    return value if value == ""

    case rule[:kind]
    when "boolean"
      return value if value == true || value == false

      errors.add(rule[:column], :invalid)
    when "integer"
      return value if value.is_a?(Integer)

      errors.add(rule[:column], :not_a_number)
    when "decimal"
      return value if value.is_a?(Numeric)
      return value if value.is_a?(String) && /\A-?\d+(\.\d+)?\z/.match?(value)

      errors.add(rule[:column], :not_a_number)
    when "text", "enumeration"
      return value if value.is_a?(String)

      errors.add(rule[:column], :invalid)
    when "date"
      return Date.iso8601(value) if value.is_a?(String)

      errors.add(rule[:column], :invalid)
    when "datetime"
      return Time.iso8601(value) if value.is_a?(String)

      errors.add(rule[:column], :invalid)
    when "relation"
      return value if value.is_a?(Integer)

      errors.add(rule[:column], :not_a_number)
    else
      value
    end
  rescue ArgumentError, TypeError
    errors.add(rule[:column], :invalid)
    nil
  end

  def assign_owner(actor)
    return unless has_attribute?(:owned_by_id)

    self.owned_by_id = actor.id
  end

  def attach_files(files, json: false)
    files.each do |name, upload|
      if upload.nil?
        public_send(name).purge if public_send(name).attached?
        next
      end
      if json
        blob = json_file_upload(name, upload)
        return false if errors.any? || blob.blank?

        public_send(name).attach(blob)
      else
        next if upload.blank?

        public_send(name).attach(upload)
      end
    end
    true
  end

  def json_file_upload(name, upload)
    unless upload.is_a?(Hash)
      errors.add(name, :invalid)
      return
    end

    data = upload.stringify_keys
    encoded = data["data"].to_s
    filename = data["filename"].to_s
    if encoded.blank? || filename.blank?
      errors.add(name, :invalid)
      return
    end

    bytes = Base64.strict_decode64(encoded)
    if bytes.bytesize > Organizations::Model::Entry::FILE_MAX_BYTES
      errors.add(name, :file_too_large)
      return
    end

    { io: StringIO.new(bytes), filename: filename, content_type: data["content_type"] }
  rescue ArgumentError
    errors.add(name, :invalid)
    nil
  end
end
