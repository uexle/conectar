# A forma aplicada de um atributo: o que está na tabela (`applied_at` marca quando e `applied_shape`
# o que ficou aplicado) contra o que o editor pede. Depois de aplicado só se afrouxa na hora
# (obrigatório → opcional, único → não único, 1:1 → N:1); apertar fica pedido para a publicação.
module Organizations::ModelAttribute::Shape
  extend ActiveSupport::Concern

  APPLIED_SHAPE = %w[ identifier kind required unique related_model_id cardinality junction_model_id ].freeze
  RELAXABLE_SHAPE = %w[ required unique cardinality ].freeze

  included do
    before_create :snapshot_applied_shape, if: -> { applied_at.present? && applied_shape.blank? }
    before_validation :drop_stale_backfill
    before_validation :apply_one_to_one_unique
    validate :applied_shape_stays
  end

  # Sem instantâneo (linha anterior à coluna, `applied_at` posto à mão) vale o estado actual.
  def applied?
    applied_at.present?
  end

  # Falta aplicar: nunca aplicado, ou o estado desejado já não é o que está na tabela.
  def unpublished?
    !applied? || shape_pending?
  end

  def shape_pending?
    applied_shape.present? && applied_shape != desired_shape
  end

  # O que está na tabela, não o que o editor já pede: o contrato (Entry, API) só muda na publicação.
  def applied_value(key)
    applied_shape.present? ? applied_shape[key] : attribute_in_database(key)
  end

  def applied_required? = applied_value("required") ? true : false
  def applied_unique? = applied_value("unique") ? true : false
  def applied_cardinality = applied_value("cardinality")

  def relaxable_required?
    applied? && applied_required? && !junction_endpoint?
  end

  # Opcional → obrigatório depois de publicado: a publicação confere os vazios e, se há, preenche.
  def tightenable_required?
    applied? && !applied_required? && !n_to_n?
  end

  # Preencher os vazios só vale para um valor escrito de um tipo que aceita padrão.
  def accepts_backfill?
    self.class::DEFAULT_KINDS.include?(kind)
  end

  def relaxable_unique?
    applied? && applied_unique? && !n_to_n? && applied_cardinality != "one_to_one"
  end

  # Opcional → único, ou N:1 → 1:1: a publicação confere os duplicados antes de criar o índice.
  def tightenable_unique?
    applied? && !applied_unique? && persistable_column?
  end

  def tightenable_cardinality?
    applied? && kind == "relation" && applied_cardinality == "n_to_one"
  end

  def relaxable_cardinality?
    applied? && kind == "relation" && applied_cardinality == "one_to_one"
  end

  def desired_shape
    { "required" => required?, "unique" => unique?, "cardinality" => cardinality }
  end

  def mark_applied!(time = Time.current)
    update_columns(applied_at: time, applied_shape: desired_shape, backfill_value: nil)
  end

  private
  def snapshot_applied_shape
    self.applied_shape = desired_shape
  end

  # O preenchimento só tem sentido enquanto o pedido é opcional → obrigatório; desfeito o pedido, sai.
  def drop_stale_backfill
    self.backfill_value = nil unless required? && tightenable_required?
  end

  def apply_one_to_one_unique
    self.unique = true if kind == "relation" && cardinality == "one_to_one"
    self.unique = false if relaxing_to_many?
  end

  def tightening_to_one?
    persisted? && tightenable_cardinality? && cardinality == "one_to_one"
  end

  def relaxing_to_many?
    persisted? && applied? && kind == "relation" && applied_cardinality == "one_to_one" && cardinality == "n_to_one"
  end

  def applied_shape_stays
    return if new_record? || applied_at.blank?

    (APPLIED_SHAPE - RELAXABLE_SHAPE).each do |attribute|
      next unless will_save_change_to_attribute?(attribute)

      errors.add(attribute, :immutable)
    end
    errors.add(:required, :immutable) if required? && !applied_required? && !tightenable_required?
    errors.add(:required, :immutable) if !required? && applied_required? && !relaxable_required?
    errors.add(:unique, :immutable) if unique? && !applied_unique? && !tightenable_unique?
    errors.add(:unique, :immutable) if !unique? && applied_unique? && !relaxable_unique? && !relaxing_to_many?
    errors.add(:cardinality, :immutable) if cardinality != applied_cardinality && !relaxing_to_many? && !tightening_to_one?
  end
end
