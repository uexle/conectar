# Opções de um campo de relação (1:N, 1:1 e N:N) no formulário e na API: só registros que o ator
# pode ler; numa 1:1, sem os alvos já tomados por outro registro.
module Organizations::Model::Entry::Choices
  extend ActiveSupport::Concern

  CHOICE_LIMIT = 20

  class_methods do
    def allows_relation_id?(rule, id, actor:, record:)
      return false if id.blank?

      choice_scope(rule, actor:, record:).where(id: id.to_i).exists?
    end

    def search_choices(rule, actor:, record:, q: nil, exclude_ids: [], limit: CHOICE_LIMIT)
      target = Organizations::Model.find_by(id: rule[:related_model_id])
      return none unless target&.live?

      klass = self.for(target)
      scope = choice_scope(rule, actor:, record:)
      scope = scope.where.not(id: exclude_ids) if Array(exclude_ids).any?
      klass.filter_choice_query(scope, q).order(:id).limit(limit)
    end

    def linked_choices(rule, actor:, record:, q: nil, limit: CHOICE_LIMIT)
      return none unless record&.persisted?

      if junction_has_extras?(rule)
        return extra_link_choices(rule, actor:, record:, q:, limit:)
      end

      columns = junction_columns(rule)
      return none if columns.empty?

      this_col, other_col = columns
      junction = Organizations::Model.find_by(id: rule[:junction_model_id])
      return none unless junction&.live?

      target = Organizations::Model.find_by(id: rule[:related_model_id])
      return none unless target&.live?

      klass = self.for(target)
      ids = self.for(junction).where(this_col => record.id).select(other_col)
      klass.filter_choice_query(
        klass.visible_to(actor, target, action: :read).where(id: ids),
        q
      ).order(:id).limit(limit)
    end

    def inverse_choices(source, column, actor:, record:, q: nil, limit: CHOICE_LIMIT)
      return none unless record&.persisted?
      return none unless source&.live?

      klass = self.for(source)
      klass.filter_choice_query(
        klass.visible_to(actor, source, action: :read).where(column => record.id),
        q
      ).order(:id).limit(limit)
    end

    def choice_scope(rule, actor:, record:)
      target = Organizations::Model.find_by(id: rule[:related_model_id])
      return none unless target&.live?

      scope = self.for(target).visible_to(actor, target, action: :read)
      return scope unless rule[:cardinality] == "one_to_one"

      # Quem está na lixeira continua com o alvo: restaurar não pode colidir com o índice único.
      taken = with_discarded.where.not(rule[:column] => nil)
      taken = taken.where.not(id: record.id) if record&.persisted?
      current = record&.read_attribute(rule[:column])
      taken = taken.where.not(rule[:column] => current) if current.present?
      scope.where.not(id: taken.select(rule[:column]))
    end

    def filter_choice_query(scope, q)
      q = q.to_s.strip
      return scope if q.blank?

      table = quoted_table_name
      clauses = []
      binds = []
      if q.match?(/\A\d+\z/)
        clauses << "#{table}.id = ?"
        binds << q.to_i
      end
      Array(listing_catalog&.search).each do |column|
        clauses << "#{table}.#{connection.quote_column_name(column)} LIKE ? ESCAPE '\\'"
        binds << "%#{sanitize_sql_like(q)}%"
      end
      return scope.none if clauses.empty?

      scope.where(clauses.join(" OR "), *binds)
    end

    private
    def extra_link_choices(rule, actor:, record:, q:, limit:)
      columns = junction_columns(rule)
      return none if columns.empty?

      junction = Organizations::Model.find_by(id: rule[:junction_model_id])
      return none unless junction&.live?

      klass = self.for(junction)
      klass.filter_choice_query(
        klass.visible_to(actor, junction, action: :read).where(columns.first => record.id),
        q
      ).order(:id).limit(limit)
    end
  end
end
