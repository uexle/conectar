class Organizations::Model < Tenancy::Record
  include Formable::Presentable
  include Formable::Queryable

  IDENTIFIER_FORMAT = /\A[a-z][a-z0-9_]{1,63}\z/
  RESERVED_IDENTIFIERS = %w[ models new edit publication attributes ].freeze
  STATUSES = %w[ draft publishing published error ].freeze
  PLAN_LIMIT = 30

  shown_by :id, :name, :identifier, :publication_status, :owned
  edited_by :name, :owned, :display_attribute_id
  created_with :name

  listed_by columns: %w[ id name identifier junction publication_status ],
            types: {
              id: :integer,
              name: :text,
              identifier: :text,
              junction: :boolean,
              publication_status: {
                kind: :enumeration,
                values: STATUSES,
                colors: { draft: "ghost", publishing: "info", published: "success", error: "error" }
              }
            },
            search: %w[ name identifier ],
            filters: { publication_status: STATUSES },
            sorts: %w[ id name identifier junction publication_status ],
            default_sort: "name"

  belongs_to :project, class_name: "Organizations::Project", inverse_of: :models
  has_many :unique_keys, -> { includes(:members).order(:position, :id) }, class_name: "Organizations::ModelUniqueKey",
           inverse_of: :model, dependent: :destroy
  has_many :model_attributes, -> { order(:position, :id) }, class_name: "Organizations::ModelAttribute",
           inverse_of: :model, dependent: :destroy
  belongs_to :display_attribute, class_name: "Organizations::ModelAttribute", optional: true
  has_many :junction_links, class_name: "Organizations::ModelAttribute", foreign_key: :junction_model_id,
           inverse_of: :junction_model, dependent: :delete_all

  before_validation :assign_identifier, on: :create
  after_save :sync_junction_owned, if: -> { saved_change_to_owned? && !junction? && !previously_new_record? }
  after_save :bump_catalog_version, if: -> { (saved_change_to_name? || saved_change_to_owned? || saved_change_to_display_attribute_id?) && !previously_new_record? }
  before_destroy :keep_published

  normalizes :name, with: ->(name) { name.to_s.strip }
  normalizes :identifier, with: ->(identifier) { identifier.to_s.strip.downcase }

  validates :name, :identifier, :publication_status, presence: true
  validates :identifier, format: { with: IDENTIFIER_FORMAT }, uniqueness: { scope: :project_id }
  validates :publication_status, inclusion: { in: STATUSES }
  validate :identifier_not_reserved
  validate :identifier_stays_after_publish
  validate :owned_stays_on_after_publish
  validate :junction_owned_stays
  validate :display_attribute_eligible

  def self.published_identifiers(project_identifier: nil)
    scope = live
    if project_identifier.present?
      scope = scope.joins(:project).where(organizations_projects: { identifier: project_identifier })
    end
    scope.order(:identifier).pluck(:identifier)
  end

  def self.catalog
    where(junction: false)
  end

  # Já foi publicado: tabela, UI e API existem mesmo que um re-publish esteja em curso ou tenha falhado.
  def self.live
    where.not(published_at: nil)
  end

  def self.counted_toward_plan_limit
    catalog.live.or(catalog.where(publication_status: "publishing"))
  end

  # Campo de exibição: atributo aplicado, numa coluna, de um tipo que pode dar nome ao registro.
  def display_attribute_choices
    model_attributes.select { |attribute| display_attribute_choice?(attribute) }
  end

  def over_plan_limit?
    return false if junction?
    return false unless Platform::Organization.limited_for?(Tenancy::Record.current_tenant)

    self.class.counted_toward_plan_limit.where.not(id: id).count >= PLAN_LIMIT
  end

  # O nome de um stream do Cable do modelo (`:records`, `:presence`, `:structure`): com o tenant, nunca cruza organizações.
  def self.stream_name(id, topic) = [ Tenancy::Record.current_tenant, topic, id ].join(":")

  def live? = published_at.present?
  def publication_draft? = publication_status == "draft"
  def publication_publishing? = publication_status == "publishing"
  def publication_published? = publication_status == "published"
  def publication_error? = publication_status == "error"

  def unpublished_changes?
    return false if publication_publishing?
    return true if published_at.blank? || publication_error?
    return true if model_attributes.any? { |attribute| attribute.persisted? && attribute.unpublished? }
    return true if unique_key_records.any?(&:unpublished?)

    owned_column_pending?
  end

  # Consulta direta: o modelo pode ter vindo de uma coleção com `strict_loading`, que não deixa
  # carregar a associação depois.
  def unique_key_records
    Organizations::ModelUniqueKey.where(model_id: id).includes(:members).order(:position, :id)
  end

  def owned_column_pending?
    return false unless owned?
    return false if physical_table_name.blank?

    connection = self.class.connection
    connection.table_exists?(assigned_table_name) &&
      !connection.column_exists?(assigned_table_name, "owned_by_id")
  end

  def assigned_table_name
    physical_table_name.presence || "p#{project_id}_#{identifier}"
  end

  def junction_origin
    return unless junction?

    junction_links.select(&:n_to_n?).min_by(&:id)
  end

  def junction_endpoints
    origin = junction_origin
    return [] unless origin

    sides = [ origin.model_id, origin.related_model_id ]
    model_attributes.select { |attribute|
      attribute.kind == "relation" && attribute.cardinality == "n_to_one" && sides.include?(attribute.related_model_id)
    }.sort_by(&:id).first(2)
  end

  def publish_later
    with_lock do
      reload
      if publication_publishing?
        errors.add(:base, :publishing)
        return false
      end
      if published_at.blank?
        if junction?
          errors.add(:base, :origin)
          return false
        end
        if over_plan_limit?
          errors.add(:base, :plan_limit)
          return false
        end
      end

      publication = Organizations::Model::Publication.new(self)
      unless publication.valid?
        errors.add(:base, publication.error_message)
        return false
      end

      update!(publication_status: "publishing", publication_error: nil)
      audit_publication("publish_requested")
    end
    broadcast_publication
    Organizations::PublishModelJob.perform_later(self)
    true
  end

  # Cada passo da publicação avisa os construtores abertos neste modelo, depois de soltar o lock.
  def apply_publication!
    applied = with_lock do
      reload
      next unless publication_publishing?

      publication = Organizations::Model::Publication.new(self)
      unless publication.valid?
        mark_publication_error(publication.error_message)
        next false
      end

      transaction do
        publication.apply!
        now = Time.current
        model_attributes.each { |attribute| attribute.mark_applied!(now) if attribute.unpublished? }
        bump_catalog_version
        update!(
          publication_status: "published",
          published_at: published_at || now,
          physical_table_name: assigned_table_name,
          publication_error: nil
        )
        audit_publication("published", metadata: { requested_by: publication_requested_by }.compact)
      end
      true
    end
    broadcast_publication unless applied.nil?
    applied
  rescue StandardError => error
    mark_publication_error(error.message)
    broadcast_publication
    Rails.error.report(error)
    false
  end

  # Pede aos construtores abertos neste modelo que o leiam de novo: o refresh tem debounce e sai
  # depois da transação que mudou o status.
  def broadcast_publication = Turbo::StreamsChannel.broadcast_refresh_later_to(self.class.stream_name(id, :structure))

  # A ordem dos campos vale na hora, sem Publish: não é estrutura, mas a grade, o formulário, a API e
  # o campo de exibição padrão a seguem, então sobe a versão do catálogo. `ids` são todos os atributos
  # fora das pontas do auxiliar, na ordem nova; as pontas ficam à frente.
  def reorder_attributes(ids)
    endpoints = junction_endpoints
    movable = model_attributes.reject { |attribute| endpoints.include?(attribute) }
    ids = Array(ids).map(&:to_s)
    if publication_publishing?
      errors.add(:base, :publishing)
      return false
    end
    unless ids.sort == movable.map { |attribute| attribute.id.to_s }.sort
      errors.add(:base, :attribute_order)
      return false
    end

    start = endpoints.filter_map(&:position).max.to_i
    transaction do
      ids.each_with_index do |id, index|
        Organizations::ModelAttribute.where(model_id: self.id, id:).update_all(position: start + index + 1)
      end
      bump_catalog_version
    end
    model_attributes.reset
    true
  end

  def remove
    if published_at.present?
      errors.add(:base, :published)
      return false
    end

    transaction { audit_publication("deleted") if destroy }
    destroyed?
  end

  # `Entry.for` guarda uma classe por versão: tudo o que o catálogo lê (publicação, nome, valores de
  # enumeração, padrão) sobe a versão de todos os modelos do tenant, porque a classe de A guarda a de B
  # nas relações. Roda na transação da mudança, então nenhum leitor vê a versão sem a mudança.
  def bump_catalog_version
    self.class.update_all("catalog_version = catalog_version + 1")
    self.catalog_version = self.class.where(id:).pick(:catalog_version)
    clear_attribute_change(:catalog_version)
  end

  def audit_label = name

  private
  def assign_identifier
    return if identifier.present?
    return if name.blank?

    base = Organizations::CatalogSlug.from(name, fallback: "model")
    self.identifier = loop do
      candidate = "#{base}_#{Organizations::CatalogSlug.token}"[0, Organizations::CatalogSlug::MAX_LENGTH]
      break candidate unless RESERVED_IDENTIFIERS.include?(candidate) || identifier_taken?(candidate)
    end
  end

  def identifier_taken?(candidate)
    scope = self.class.where(project_id:, identifier: candidate)
    scope = scope.where.not(id:) if persisted?
    scope.exists?
  end

  def identifier_not_reserved
    return if identifier.blank?
    return unless RESERVED_IDENTIFIERS.include?(identifier)

    errors.add(:identifier, :reserved)
  end

  def identifier_stays_after_publish
    return if published_at.blank?
    return unless will_save_change_to_identifier?

    errors.add(:identifier, :immutable)
  end

  def owned_stays_on_after_publish
    return if published_at.blank?
    return unless will_save_change_to_owned? && !owned?

    errors.add(:owned, :immutable)
  end

  def junction_owned_stays
    return unless junction?
    return if new_record?
    return unless will_save_change_to_owned?

    errors.add(:owned, :immutable)
  end

  def display_attribute_eligible
    return if display_attribute_id.blank?
    return if display_attribute&.model_id == id && display_attribute_choice?(display_attribute)

    errors.add(:display_attribute_id, :inclusion)
  end

  def display_attribute_choice?(attribute)
    attribute.applied? && Organizations::AttributeKind.fetch(attribute.kind).display_field?
  end

  def sync_junction_owned
    ids = model_attributes.select(&:n_to_n?).map(&:junction_model_id).compact
    Organizations::Model.where(id: ids).each do |junction|
      next if junction.owned? == owned?
      next if junction.published_at.present? && junction.owned? && !owned?

      junction.update_columns(owned:)
    end
  end

  def keep_published
    return if published_at.blank?
    return if destroyed_by_association

    errors.add(:base, :published)
    throw :abort
  end

  def mark_publication_error(message)
    update_columns(publication_status: "error", publication_error: message)
    audit_publication("publication_failed", outcome: "failure", metadata: { error: message.to_s.truncate(500) }, strict: false)
  end

  # A trilha é manual aqui: rascunho e atributo não geram evento, só o ciclo de publicação.
  def audit_publication(action, outcome: "success", metadata: nil, strict: true)
    Audit::Recorder.record(trail: Organizations::AuditEvent, action: "model.#{action}", auditable: self, outcome:, metadata:, strict:)
  end

  # O job publica sem sessão (`system`): quem pediu fica no evento do pedido, não se inventa.
  def publication_requested_by
    Organizations::AuditEvent.where(action: "model.publish_requested", auditable_type: self.class.name, auditable_id: id).order(:id).last&.actor_label
  end
end
