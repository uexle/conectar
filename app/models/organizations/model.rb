class Organizations::Model < Tenancy::Record
  include Formable::Presentable
  include Formable::Queryable

  IDENTIFIER_FORMAT = /\A[a-z][a-z0-9_]{1,63}\z/
  RESERVED_IDENTIFIERS = %w[ models new edit publication attributes ].freeze
  STATUSES = %w[ draft publishing published error ].freeze
  PLAN_LIMIT = 30

  shown_by :id, :name, :identifier, :publication_status, :owned
  edited_by :name, :identifier, :owned
  created_with :name, :identifier

  listed_by columns: %w[ id name identifier publication_status ],
            search: %w[ name identifier ],
            filters: { publication_status: STATUSES },
            sorts: %w[ id name identifier publication_status ],
            default_sort: "name"

  belongs_to :project, class_name: "Organizations::Project", inverse_of: :models
  has_many :model_attributes, -> { order(:position, :id) }, class_name: "Organizations::ModelAttribute",
           inverse_of: :model, dependent: :destroy

  before_destroy :keep_published

  normalizes :name, with: ->(name) { name.to_s.strip }
  normalizes :identifier, with: ->(identifier) { identifier.to_s.strip.downcase }

  validates :name, :identifier, :publication_status, presence: true
  validates :identifier, format: { with: IDENTIFIER_FORMAT }, uniqueness: { scope: :project_id }
  validates :publication_status, inclusion: { in: STATUSES }
  validate :identifier_not_reserved
  validate :identifier_stays_after_publish
  validate :owned_stays_on_after_publish

  def self.published_identifiers(project_identifier: nil)
    scope = where(publication_status: "published")
    if project_identifier.present?
      scope = scope.joins(:project).where(organizations_projects: { identifier: project_identifier })
    end
    scope.order(:identifier).pluck(:identifier)
  end

  def self.counted_toward_plan_limit
    where(publication_status: %w[ published publishing ])
  end

  def publication_draft? = publication_status == "draft"
  def publication_publishing? = publication_status == "publishing"
  def publication_published? = publication_status == "published"
  def publication_error? = publication_status == "error"

  def assigned_table_name
    physical_table_name.presence || "p#{project_id}_#{identifier}"
  end

  def publish_later
    with_lock do
      reload
      if publication_publishing?
        errors.add(:base, :publishing)
        return false
      end
      if published_at.blank? && over_plan_limit?
        errors.add(:base, :plan_limit)
        return false
      end

      publication = Organizations::Model::Publication.new(self)
      unless publication.valid?
        errors.add(:base, publication.error_message)
        return false
      end

      update!(publication_status: "publishing", publication_error: nil)
    end
    Organizations::PublishModelJob.perform_later(self)
    true
  end

  def apply_publication!
    with_lock do
      reload
      return unless publication_publishing?

      publication = Organizations::Model::Publication.new(self)
      unless publication.valid?
        mark_publication_error(publication.error_message)
        return false
      end

      transaction do
        publication.apply!
        now = Time.current
        model_attributes.where(applied_at: nil).update_all(applied_at: now)
        update!(
          publication_status: "published",
          published_at: published_at || now,
          physical_table_name: assigned_table_name,
          publication_error: nil
        )
      end
    end
    true
  rescue StandardError => error
    mark_publication_error(error.message)
    Rails.error.report(error)
    false
  end

  def remove
    if published_at.present?
      errors.add(:base, :published)
      return false
    end

    destroy
    destroyed?
  end

  private
  def identifier_not_reserved
    return if identifier.blank?
    return unless RESERVED_IDENTIFIERS.include?(identifier)

    errors.add(:identifier, :reserved)
  end

  def over_plan_limit?
    self.class.counted_toward_plan_limit.where.not(id: id).count >= PLAN_LIMIT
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

  def keep_published
    return if published_at.blank?
    return if destroyed_by_association

    errors.add(:base, :published)
    throw :abort
  end

  def mark_publication_error(message)
    update_columns(publication_status: "error", publication_error: message)
  end
end
