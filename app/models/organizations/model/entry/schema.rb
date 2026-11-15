# O catálogo aplicado de um modelo vira a classe: tabela, regras por atributo, associações,
# anexos e a consulta da listagem.
module Organizations::Model::Entry::Schema
  extend ActiveSupport::Concern

  RELATION_CARDINALITIES = %w[ n_to_one one_to_one ].freeze

  included do
    class_attribute :attribute_labels, instance_accessor: false, default: {}
    class_attribute :catalog_rules, instance_accessor: false, default: []
    class_attribute :link_rules, instance_accessor: false, default: []
    class_attribute :unique_key_rules, instance_accessor: false, default: []
    class_attribute :schema_display_name, instance_accessor: false
    class_attribute :schema_model_id, instance_accessor: false
    class_attribute :schema_project_id, instance_accessor: false
    class_attribute :schema_identifier, instance_accessor: false
    class_attribute :schema_junction, instance_accessor: false, default: false
    class_attribute :display_rule, instance_accessor: false
  end

  class_methods do
    # Registro novo com o valor padrão dos atributos que o têm (formulário *new*).
    def new_with_defaults
      new(catalog_rules.filter_map { |rule| [ rule[:column], rule[:default] ] if rule[:default] }.to_h)
    end

    def catalog_rule_for(name)
      catalog_rules.find { |rule| rule[:column] == name.to_s || rule[:identifier] == name.to_s }
    end

    def scalar_param_names
      catalog_rules.filter_map { |rule| rule[:column] if Organizations::AttributeKind.fetch(rule[:kind]).scalar? }
    end

    def relation_param_names
      catalog_rules.filter_map { |rule| rule[:column] if relation_rule?(rule) }
    end

    def file_param_names
      catalog_rules.filter_map { |rule| rule[:identifier] if rule[:kind] == "file" }
    end

    def with_attached_files
      file_param_names.reduce(all) { |scope, name| scope.public_send(:"with_attached_#{name}") }
    end

    def with_catalog_includes
      names = reflect_on_all_associations(:belongs_to).map(&:name)
      scope = names.any? ? includes(*names) : all
      scope.with_attached_files
    end

    def load_catalog!(schema_model)
      self.table_name = schema_model.assigned_table_name
      self.schema_display_name = schema_model.name
      self.schema_model_id = schema_model.id
      self.schema_project_id = schema_model.project_id
      self.schema_identifier = schema_model.identifier
      self.schema_junction = schema_model.junction?
      reset_column_information
      columns_hash

      persistable = applied_persistable(schema_model)
      scalars = persistable.select { |attribute| attribute_kind(attribute).scalar? }
      relations = persistable.select { |attribute| relation_attribute?(attribute) }
      files = applied_files(schema_model)
      labels = persistable.to_h { |attribute| [ attribute.column_name, attribute.name ] }
      relations.each { |attribute| labels[attribute.identifier] = attribute.name }
      files.each { |attribute| labels[attribute.identifier] = attribute.name }
      links = applied_links(schema_model)
      links.each { |attribute| labels[attribute.identifier] = attribute.name }
      self.attribute_labels = labels
      self.catalog_rules = persistable.map { |attribute| rule_for(attribute) } + files.map { |attribute| rule_for(attribute) }
      self.link_rules = links.map { |attribute| rule_for(attribute) }
      self.unique_key_rules = applied_unique_keys(schema_model, persistable)
      self.display_rule = applied_display_rule(schema_model, scalars)

      associate_owner if owned_column?(schema_model)
      associate_relations(relations)
      associate_files(files)

      search = scalars.select { |attribute| attribute_kind(attribute).blank_string? }.map(&:column_name)
      sorts = [ "id", *scalars.map(&:column_name), *relations.map(&:column_name) ]
      relation_includes = relations.map(&:identifier).select { |name| reflect_on_association(name) }
      relation_includes << :owned_by if owned_column?(schema_model) && reflect_on_association(:owned_by)
      labels["owned_by"] = I18n.t("model_builder.built_in.owned_by") if owned_column?(schema_model)
      # Só a consulta: o que se mostra e se edita sai das regras (DataGrid::Column, RecordPanel, RecordForm).
      queried_by types: listing_types(scalars, relations, files, links, schema_model),
                 search:, equals: listing_equals(scalars), filters: listing_filters(scalars),
                 sorts:, default_sort: "id", includes: relation_includes
    end

    private
    def applied_persistable(schema_model)
      Organizations::ModelAttribute.where(model_id: schema_model.id).where.not(applied_at: nil).order(:position, :id).select(&:persistable_column?)
    end

    # Chaves aplicadas valem enquanto o índice existe, mesmo com a remoção já pedida.
    def applied_unique_keys(schema_model, persistable)
      by_id = persistable.index_by(&:id)
      Organizations::ModelUniqueKey.where(model_id: schema_model.id).where.not(applied_at: nil).order(:position, :id).filter_map do |key|
        members = key.attribute_ids.filter_map { |id| by_id[id] }
        next if members.size != key.attribute_ids.size

        { columns: members.map(&:column_name), labels: members.map(&:name) }
      end
    end

    # O campo de exibição marcado; sem marca, o primeiro texto aplicado na ordem do catálogo.
    def applied_display_rule(schema_model, scalars)
      attribute = scalars.find { |candidate| candidate.id == schema_model.display_attribute_id && attribute_kind(candidate).display_field? } ||
        scalars.find { |candidate| candidate.kind == "text" }
      { column: attribute.column_name, kind: attribute.kind } if attribute
    end

    def applied_links(schema_model)
      Organizations::ModelAttribute.where(model_id: schema_model.id, kind: "relation", cardinality: "n_to_n").where.not(applied_at: nil).order(:position, :id)
    end

    def applied_files(schema_model)
      Organizations::ModelAttribute.where(model_id: schema_model.id, kind: "file").where.not(applied_at: nil).order(:position, :id)
    end

    def rule_for(attribute)
      {
        column: attribute.column_name,
        identifier: attribute.identifier,
        kind: attribute.kind,
        required: attribute.applied_required?,
        unique: attribute.applied_unique?,
        enum_values: attribute.enum_value_names,
        enum_colors: attribute.enum_color_map,
        cardinality: attribute.applied_cardinality,
        related_model_id: attribute.related_model_id,
        junction_model_id: attribute.junction_model_id,
        default: attribute.accepts_default? ? attribute.default_value : nil,
        position: attribute.position,
        history_values: attribute.history_values? && attribute.accepts_history_values?
      }
    end

    def relation_attribute?(attribute)
      attribute.kind == "relation" && RELATION_CARDINALITIES.include?(attribute.cardinality)
    end

    def relation_rule?(rule)
      rule[:kind] == "relation" && RELATION_CARDINALITIES.include?(rule[:cardinality])
    end

    def owned_column?(schema_model)
      schema_model.owned? && column_names.include?("owned_by_id")
    end

    def listing_types(scalars, relations, files, links, schema_model)
      types = {}
      (scalars + relations + files).each do |attribute|
        rule = rule_for(attribute)
        types[rule[:column]] = rule
      end
      links.each do |attribute|
        types[attribute.identifier] = rule_for(attribute).merge(column: attribute.identifier)
      end
      if owned_column?(schema_model)
        types["owned_by"] = { kind: "relation", identifier: "owned_by", column: "owned_by" }
      end
      types
    end

    def listing_equals(scalars)
      [ "id", *scalars.filter_map { |attribute| attribute.column_name if attribute_kind(attribute).exact_match? } ]
    end

    # Todo atributo que filtra, as enumerações antes (a primeira é a do `filter=valor`).
    def listing_filters(scalars)
      filters = scalars.filter_map do |attribute|
        values = attribute_kind(attribute).filter_values(enum_values: attribute.enum_value_names)
        [ attribute, values ] if values
      end
      filters.sort_by.with_index { |(attribute, _), index| [ attribute.kind == "enumeration" ? 0 : 1, index ] }
             .to_h { |attribute, values| [ attribute.column_name, values ] }
    end

    def attribute_kind(attribute) = Organizations::AttributeKind.fetch(attribute.kind)

    def associate_owner
      return if reflect_on_association(:owned_by)

      belongs_to :owned_by, class_name: "Organizations::User", optional: true, foreign_key: :owned_by_id
    end

    def associate_relations(relations)
      relations.each do |attribute|
        next if reflect_on_association(attribute.identifier)

        related = Organizations::Model.find_by(id: attribute.related_model_id)
        next unless related&.live? && related.physical_table_name.present?

        belongs_to attribute.identifier.to_sym,
          class_name: self.for(related).name,
          foreign_key: attribute.column_name,
          optional: true
      end
    end

    def associate_files(files)
      files.each do |attribute|
        name = attribute.identifier.to_sym
        next if reflect_on_attachment(name)

        has_one_attached name
      end
    end
  end
end
