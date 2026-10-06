class Organizations::Model::Publication
  def initialize(model)
    @model = model
  end

  def valid?
    @messages = []
    check_plan_limit
    check_additive
    @messages.empty?
  end

  def error_message
    Array(@messages).to_sentence
  end

  def apply!
    raise ArgumentError, error_message unless valid?

    if @model.physical_table_name.blank?
      create_physical_table
    else
      add_pending_columns
    end
    add_owner_column if @model.owned_column_pending?
    apply_junctions
  end

  private
  def check_plan_limit
    return if @model.published_at.present? || @model.junction?
    return if Organizations::Model.counted_toward_plan_limit.where.not(id: @model.id).count < Organizations::Model::PLAN_LIMIT

    @messages << I18n.t("activerecord.errors.models.organizations/model.plan_limit")
  end

  def check_additive
    pending.select(&:required?).each do |attribute|
      next if @model.physical_table_name.blank?

      @messages << I18n.t("activerecord.errors.models.organizations/model_attribute.attributes.required.optional_after_publish")
    end
  end

  def create_physical_table
    connection.create_table(table_name) do |t|
      persistable_pending.each { |attribute| define_column(t, attribute) }
      t.integer :owned_by_id if @model.owned?
      t.timestamps
    end
    add_owner_foreign_key if @model.owned?
    persistable_pending.each { |attribute| add_unique_index(attribute) }
    add_pair_unique_index
  end

  def add_pending_columns
    persistable_pending.each do |attribute|
      connection.add_column(table_name, attribute.column_name, column_type(attribute))
      add_unique_index(attribute)
    end
  end

  def add_owner_column
    connection.add_column(table_name, :owned_by_id, :integer)
    add_owner_foreign_key
  end

  def add_owner_foreign_key
    connection.add_index(table_name, :owned_by_id)
    connection.add_foreign_key(table_name, "organizations_users", column: "owned_by_id")
  end

  def add_unique_index(attribute)
    return unless attribute.unique?

    connection.add_index(table_name, attribute.column_name, unique: true)
  end

  def add_pair_unique_index
    return unless @model.junction_origin&.unique?

    columns = @model.junction_endpoints.map(&:column_name)
    return unless columns.size == 2

    connection.add_index(table_name, columns, unique: true)
  end

  def apply_junctions
    ids = pending.select(&:n_to_n?).map(&:junction_model_id).compact.uniq
    Organizations::Model.includes(:junction_links, :model_attributes).where(id: ids).each do |junction|
      next if junction.physical_table_name.present? && !junction.unpublished_changes?

      self.class.new(junction).apply!
      now = Time.current
      junction.model_attributes.where(applied_at: nil).update_all(applied_at: now)
      junction.update_columns(
        publication_status: "published",
        published_at: junction.published_at || now,
        physical_table_name: junction.assigned_table_name,
        publication_error: nil
      )
    end
  end

  def define_column(table, attribute)
    table.column attribute.column_name, column_type(attribute), null: !attribute.required?
  end

  def column_type(attribute)
    case attribute.kind
    when "text" then :text
    when "integer" then :integer
    when "decimal" then :decimal
    when "boolean" then :boolean
    when "date" then :date
    when "datetime" then :datetime
    when "enumeration" then :string
    when "relation" then :integer
    end
  end

  def persistable_pending
    pending.select(&:persistable_column?)
  end

  def pending
    @model.model_attributes.reject(&:applied_at)
  end

  def table_name
    @model.assigned_table_name
  end

  def connection
    @model.class.connection
  end
end
