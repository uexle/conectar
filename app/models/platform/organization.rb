class Platform::Organization < ApplicationRecord
  include Audit::Auditable
  include Formable::Presentable
  include Formable::Queryable

  shown_by :id, :name, :slug, :status, :plan, :created_by

  STATUSES = %w[ requested canceling processing success error canceled ].freeze
  TEST = "test"
  STANDARD = "standard"
  PLANS = [ TEST, STANDARD ].freeze
  DEFAULT_PLAN = TEST
  SLUG_FORMAT = /\A[a-z0-9]{3,32}\z/
  RETRY_AFTER = 1.hour
  PROVISIONING_PHASES = %w[ received database structure project ready ].freeze
  WELCOME_DAYS = 7
  WELCOME_VIEWS = 3

  listed_by columns: %w[id name slug status plan created_by],
            types: {
              id: :integer,
              name: :text,
              slug: :text,
              status: {
                kind: :enumeration,
                values: STATUSES,
                colors: {
                  requested: "info",
                  canceling: "warning",
                  processing: "info",
                  success: "success",
                  error: "error",
                  canceled: "neutral"
                }
              },
              plan: { kind: :enumeration, values: PLANS, colors: { test: "info", standard: "primary" } },
              created_by: :relation
            },
            search: %w[name slug],
            filters: { status: STATUSES },
            sorts: %w[id name slug status plan],
            default_sort: "id",
            includes: [ :created_by ]

  belongs_to :created_by, class_name: "Platform::User", foreign_key: :created_by_platform_user_id,
             inverse_of: :organization

  audited trail: Platform::AuditEvent, except: %w[ retry_available_at provisioning_phase ready_at welcome_views ]

  before_save :mark_ready, if: -> { status_changed?(to: "success") }
  after_create_commit :provision_later
  after_commit :broadcast_provisioning, on: %i[ create update ], if: :provisioning_changed?
  after_commit :release_retry_later, on: :update, if: :retry_scheduled?

  normalizes :slug, with: ->(slug) { slug.to_s.strip.downcase }
  normalizes :name, with: ->(name) { name.to_s.strip }

  validates :name, :slug, presence: true
  validates :slug, uniqueness: true, format: { with: SLUG_FORMAT }, allow_blank: true
  validates :created_by_platform_user_id, uniqueness: true
  validates :plan, inclusion: { in: PLANS }
  validates :status, inclusion: { in: STATUSES }
  validate :slug_is_not_reserved

  def self.register(platform_user:, name:, slug:)
    existing = platform_user.organization
    if existing
      return existing unless existing.retry_allowed?

      existing.assign_attributes(name:, slug:)
      return existing unless existing.valid?

      existing.status = "requested"
      existing.retry_available_at = nil
      existing.provisioning_phase = nil
      existing.save!
      existing.provision_later
      return existing
    end

    create(name:, slug:, created_by: platform_user, plan: DEFAULT_PLAN, status: "requested")
  end

  def self.limited_for?(slug)
    return true if slug.blank?

    !exists?(slug: slug, plan: STANDARD)
  end

  def provision_later = Platform::ProvisionTenantJob.perform_later(self)

  # Quem tem a tela do ambiente aberta relê a página: o refresh não leva dado da organização.
  def broadcast_provisioning = broadcast_refresh_later_to(self, :provisioning)

  # Quando a espera acaba, a tela aberta libera a nova tentativa sem recarregar.
  def release_retry_later = Platform::ReleaseRetryJob.set(wait_until: retry_available_at).perform_later(self)

  def audit_label = "#{name} (#{slug})"

  def cancel
    return false unless requested?

    update(status: "canceling")
  end

  def requested? = status == "requested"
  def canceling? = status == "canceling"
  def processing? = status == "processing"
  def success? = status == "success"
  def errored? = status == "error"
  def canceled? = status == "canceled"

  def in_flight?
    persisted? && (requested? || canceling? || processing?)
  end

  # A just-created environment gets the welcome (address, Open and next steps) at Início until it
  # has been shown WELCOME_VIEWS times or WELCOME_DAYS days passed; after that Início shows a shortcut.
  def welcoming?
    success? && ready_at.present? && ready_at > WELCOME_DAYS.days.ago && welcome_views < WELCOME_VIEWS
  end

  # Counts one welcome without touching the row's callbacks (no broadcast, no audit).
  def count_welcome_view = increment!(:welcome_views)

  def retry_waiting?
    retry_available_at.present? && retry_available_at.future? && (errored? || canceled?)
  end

  def retry_allowed?
    (errored? || canceled?) && !retry_waiting?
  end

  def display_status
    return "unrequested" if new_record? || retry_allowed?

    status
  end

  def progress_status
    new_record? ? "unrequested" : status
  end

  # A coluna só guarda o passo do job; antes dele e no fim a fase sai do status. Em `error`, onde parou.
  def provisioning_phase
    case status
    when "requested", "canceling", "canceled" then "received"
    when "success" then "ready"
    else super || "received"
    end
  end

  def provisioning_phase_label(phase = provisioning_phase) = I18n.t(phase, scope: "provisioning.phases")

  private
  def mark_ready = self.ready_at ||= Time.current

  def audit_extra = { organization_id: id }

  def provisioning_changed?
    saved_change_to_status? || saved_change_to_provisioning_phase? || saved_change_to_retry_available_at?
  end

  def retry_scheduled?
    saved_change_to_retry_available_at? && retry_available_at.present? && (errored? || canceled?)
  end

  def audit_update_action(changes)
    if changes.key?("status") then "status_changed"
    elsif changes.key?("plan") then "plan_changed"
    else "updated"
    end
  end

  def slug_is_not_reserved
    return if slug.blank?
    return unless Tenancy::Host::RESERVED.include?(slug)

    errors.add(:slug, :reserved)
  end
end
