# O modelo auxiliar de um N:N. Um N:N novo só nasce por `save_with_junction`, que cria numa transação
# o atributo, o auxiliar, as duas pontas N:1 obrigatórias e, fora da auto-relação, o inverso já
# aplicado no alvo. Apagar o N:N em rascunho leva o auxiliar junto; as pontas não se apagam sozinhas.
# Mesmo em rascunho, um atributo não entra nem sai de N:N nem troca o alvo do auxiliar: apaga e cria outro.
module Organizations::ModelAttribute::Junction
  extend ActiveSupport::Concern

  included do
    attr_accessor :junction_name

    validates :junction_model, presence: true, on: :create, if: :n_to_n?
    validate :junction_shape_stays, on: :update
    before_destroy :keep_junction_endpoint
    after_destroy :remove_draft_junction
  end

  # Devolve true ou false como `save`. Sobre um atributo que não é um N:N novo, é só `save`.
  def save_with_junction
    return save unless n_to_n? && new_record? && junction_model.nil? && model.present?

    self.junction_model = Organizations::Model.new(project: model.project, name: junction_title, junction: true, owned: model.owned?)
    saved = valid? && create_with_junction
    self.junction_model = nil unless saved
    saved
  end

  def junction_endpoint?
    return false if id.blank?

    model&.junction_endpoints&.any? { |attribute| attribute.id == id }
  end

  private
  def junction_title
    junction_name.to_s.strip.presence || "#{model.name} #{related_model&.name}"
  end

  # `requires_new`: mesmo dentro de outra transação, uma falha não deixa auxiliar nem inverso.
  def create_with_junction
    transaction(requires_new: true) do
      junction_model.save!
      save!
      create_junction_endpoints
      create_inverse unless model_id == related_model_id
    end
    true
  rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotSaved
    false
  end

  def create_junction_endpoints
    taken = []
    [ model, related_model ].each do |target|
      identifier = Organizations::CatalogSlug.unique(
        Organizations::CatalogSlug.from(target.name, fallback: "model"),
        reserved: self.class::RESERVED_IDENTIFIERS,
        taken: ->(candidate) { taken.include?(candidate) || reserved_column?(candidate) || junction_model.model_attributes.exists?(identifier: candidate) }
      )
      taken << identifier
      junction_model.model_attributes.create!(
        name: target.name,
        identifier:,
        kind: "relation",
        cardinality: "n_to_one",
        related_model: target,
        required: true,
        unique: false
      )
    end
  end

  # Nasce aplicado: sobe o `catalog_version` do alvo.
  def create_inverse
    related_model.model_attributes.create!(
      name: model.name,
      kind: "relation",
      cardinality: "n_to_n",
      related_model: model,
      unique:,
      required: false,
      junction_model:,
      applied_at: Time.current
    )
  end

  # O aplicado já recusa pela `Shape`. Trocar o tipo limpa a cardinalidade, então cai no primeiro ramo.
  def junction_shape_stays
    return if applied?

    if will_save_change_to_cardinality? && [ cardinality_in_database, cardinality ].include?("n_to_n")
      errors.add(:cardinality, :n_to_n_fixed)
    elsif junction_model_id.present? && will_save_change_to_related_model_id?
      errors.add(:related_model, :n_to_n_fixed)
    end
  end

  def keep_junction_endpoint
    return if destroyed_by_association
    return unless junction_endpoint?

    errors.add(:base, :junction_endpoint)
    throw :abort
  end

  def remove_draft_junction
    return unless n_to_n?
    return if junction_model_id.blank?

    junction = Organizations::Model.find_by(id: junction_model_id)
    return if junction.blank? || junction.published_at.present?

    junction.destroy
  end
end
