# Chave única composta: dois ou mais atributos de um modelo que, juntos, não se repetem. Segue o ciclo
# do atributo: nasce em rascunho, o índice nasce na publicação (`applied_at`) e remover uma chave já
# aplicada é uma pendência (`removal_requested_at`) cumprida na próxima publicação. Linhas com algum
# membro vazio não entram na regra: o índice único do SQLite trata NULL como distinto.
class Organizations::ModelUniqueKey < Tenancy::Record
  MIN_MEMBERS = 2

  belongs_to :model, class_name: "Organizations::Model", inverse_of: :unique_keys
  has_many :members, -> { order(:position, :id) }, class_name: "Organizations::ModelUniqueKeyMember",
           foreign_key: :unique_key_id, inverse_of: :unique_key, dependent: :delete_all
  has_many :model_attributes, through: :members

  before_validation :assign_position, on: :create
  after_save :sync_members, if: -> { @attribute_ids }

  validate :enough_members
  validate :eligible_members
  validate :distinct_set
  validate :applied_members_stay

  def attribute_ids
    @attribute_ids || members.map(&:model_attribute_id)
  end

  def attribute_ids=(ids)
    @attribute_ids = Array(ids).compact_blank.map(&:to_i).uniq
  end

  def applied? = applied_at.present?
  def removal_pending? = removal_requested_at.present?

  # Falta cumprir na publicação: criar o índice, ou largá-lo se a remoção foi pedida.
  def unpublished?
    removal_pending? || !applied?
  end

  def member_attributes
    ids = attribute_ids
    by_id = Organizations::ModelAttribute.where(model_id:, id: ids).index_by(&:id)
    ids.filter_map { |id| by_id[id] }
  end

  def columns = member_attributes.map(&:column_name)

  def label = member_attributes.map(&:name).to_sentence(two_words_connector: " + ", last_word_connector: " + ")

  def index_name = "unique_key_#{id}"

  def mark_applied!(time = Time.current)
    update_columns(applied_at: time)
  end

  # Rascunho some; aplicada vira pendência. Devolve se a chave deixou de valer ou ficou marcada.
  def remove
    return update_columns(removal_requested_at: Time.current) if applied?

    destroy
  end

  private
  def assign_position
    return if model.blank? || position.to_i.positive?

    self.position = (model.unique_keys.maximum(:position) || 0) + 1
  end

  def enough_members
    errors.add(:base, :too_few, count: MIN_MEMBERS) if attribute_ids.size < MIN_MEMBERS
  end

  def eligible_members
    return if model.blank?

    attributes = member_attributes
    if attributes.size != attribute_ids.size || attributes.any? { |attribute| !attribute.persistable_column? }
      errors.add(:base, :ineligible)
    end
  end

  def distinct_set
    return if model.blank? || attribute_ids.size < MIN_MEMBERS

    same = model.unique_key_records.reject { |key| key.id == id || key.removal_pending? }
      .any? { |key| key.attribute_ids.sort == attribute_ids.sort }
    errors.add(:base, :taken) if same
  end

  def applied_members_stay
    return unless persisted? && applied? && @attribute_ids
    return if @attribute_ids.sort == members.map(&:model_attribute_id).sort

    errors.add(:base, :immutable)
  end

  def sync_members
    ids = @attribute_ids
    @attribute_ids = nil
    members.reset
    members.delete_all
    ids.each_with_index { |attribute_id, index| members.create!(model_attribute_id: attribute_id, position: index) }
    members.reset
  end
end
