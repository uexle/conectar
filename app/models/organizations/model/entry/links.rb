# Ligações N:N pela tabela de junção: ler, contar, substituir, acrescentar e remover. Só entram ou
# saem alvos que o ator pode ler; cada linha que entra ou sai vai para o histórico das duas pontas.
module Organizations::Model::Entry::Links
  extend ActiveSupport::Concern

  class_methods do
    def junction_has_extras?(rule)
      junction = Organizations::Model.includes(:model_attributes, :junction_links).find_by(id: rule[:junction_model_id])
      return false unless junction

      endpoint_ids = junction.junction_endpoints.map(&:id)
      applied_persistable(junction).any? { |attribute| endpoint_ids.exclude?(attribute.id) }
    end

    def link_target_model(rule)
      id = junction_has_extras?(rule) ? rule[:junction_model_id] : rule[:related_model_id]
      Organizations::Model.find_by(id:)
    end

    # `junction`: the rule's junction model, already loaded with `model_attributes` and `junction_links`.
    def junction_columns(rule, junction = nil)
      junction ||= Organizations::Model.includes(:model_attributes, :junction_links).find_by(id: rule[:junction_model_id])
      return [] unless junction

      endpoints = junction.junction_endpoints
      this_end = endpoints.find { |attribute| attribute.related_model_id == schema_model_id }
      other_end = endpoints.find { |attribute| attribute != this_end }
      this_end, other_end = endpoints if this_end.blank? || other_end.blank?
      return [] unless this_end && other_end && this_end.column_name != other_end.column_name

      [ this_end.column_name, other_end.column_name ]
    end

    def link_counts_for(records, rule, actor:)
      ids = Array(records).map(&:id)
      return {} if ids.empty?

      columns = junction_columns(rule)
      return {} if columns.empty?

      this_col, = columns
      junction = Organizations::Model.find_by(id: rule[:junction_model_id])
      return {} unless junction&.live?

      self.for(junction)
        .visible_to(actor, junction, action: :read)
        .where(this_col => ids)
        .group(this_col)
        .count
        .transform_keys(&:to_i)
    end
  end

  def replace_links!(rule, ids, actor:)
    columns = self.class.junction_columns(rule)
    return true if columns.empty? || self.class.junction_has_extras?(rule)

    this_col, = columns
    junction = Organizations::Model.find(rule[:junction_model_id])
    current = self.class.for(junction).where(this_col => id).pluck(columns.last)
    visible = allowed_link_ids(rule, actor:, ids: current)
    wanted = normalize_link_ids(ids) & allowed_link_ids(rule, actor:, ids: normalize_link_ids(ids))
    return false unless remove_links!(rule, visible - wanted, actor:)

    add_links!(rule, wanted - visible, actor:)
  end

  def add_links!(rule, ids, actor:)
    return true if self.class.junction_has_extras?(rule)

    context = link_context(rule)
    return true if context.blank?

    klass, this_col, other_col, junction = context
    ids = normalize_link_ids(ids) & allowed_link_ids(rule, actor:, ids: normalize_link_ids(ids))
    have = klass.where(this_col => id, other_col => ids).pluck(other_col)
    write_with_history do
      (ids - have).all? do |other_id|
        row = klass.new(this_col => id, other_col => other_id)
        row.owned_by_id = actor.id if junction.owned? && row.has_attribute?(:owned_by_id)
        if row.save
          row.record_link("added", actor:)
        else
          row.errors.each { |error| errors.add(:base, error.full_message) }
        end
        row.persisted?
      end
    end
  end

  def remove_links!(rule, ids, actor:)
    return true if self.class.junction_has_extras?(rule)

    context = link_context(rule)
    return true if context.blank?

    klass, this_col, other_col, = context
    ids = normalize_link_ids(ids) & allowed_link_ids(rule, actor:, ids: normalize_link_ids(ids))
    return true if ids.empty?

    write_with_history do
      klass.where(this_col => id, other_col => ids).to_a.all? do |row|
        row.record_link("removed", actor:) if row.destroy
        row.destroyed?
      end
    end
  end

  def linked_ids(rule)
    columns = self.class.junction_columns(rule)
    return [] if columns.empty? || !persisted?

    this_col, other_col = columns
    junction = Organizations::Model.find_by(id: rule[:junction_model_id])
    return [] unless junction&.live?

    self.class.for(junction).where(this_col => id).pluck(other_col)
  end

  private
  def link_context(rule)
    columns = self.class.junction_columns(rule)
    return if columns.empty?

    junction = Organizations::Model.find_by(id: rule[:junction_model_id])
    return unless junction&.live?

    [ self.class.for(junction), columns.first, columns.last, junction ]
  end

  def normalize_link_ids(ids)
    Array(ids).map(&:to_i).uniq.reject(&:zero?)
  end

  def allowed_link_ids(rule, actor:, ids:)
    target = Organizations::Model.find_by(id: rule[:related_model_id])
    return [] unless target&.live?

    self.class.for(target).visible_to(actor, target, action: :read).where(id: ids).pluck(:id)
  end

  def apply_links(links, actor:)
    links.all? { |rule, changes| persist_link_changes(rule, changes, actor:) }
  end

  def persist_link_changes(rule, changes, actor:)
    if changes.key?(:replace)
      return replace_links!(rule, changes[:replace], actor:)
    end

    ok = true
    ok = remove_links!(rule, changes[:remove], actor:) if ok && changes.key?(:remove)
    ok = add_links!(rule, changes[:add], actor:) if ok && changes.key?(:add)
    ok
  end
end
