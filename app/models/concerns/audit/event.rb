# Uma linha por ação auditada, igual nas duas persistências. Append-only: uma linha gravada
# nunca é editada nem apagada, só expira por idade (`purge_expired`). Os rótulos de ator e
# sujeito são cópia do momento: o histórico sobrevive à exclusão de quem agiu.
module Audit::Event
  extend ActiveSupport::Concern

  OUTCOMES = %w[ success failure denied ].freeze
  SOURCES = %w[ web api job system ].freeze
  CATEGORIES = %w[ user group role organization project model setting session password token account email request ].freeze
  RETENTION = 365.days
  PURGE_BATCH_SIZE = 1000

  included do
    include Formable::Presentable
    include Formable::Queryable

    shown_by :created_at, :outcome, :action, :actor_label, :subject_label, :source, :ip_address, :request_id

    listed_by columns: %w[ created_at outcome action actor_label subject_label ],
              types: {
                created_at: :datetime,
                outcome: { kind: :enumeration, values: OUTCOMES, colors: { success: "success", failure: "error", denied: "warning" } },
                action: { kind: :enumeration, values: Audit::ACTIONS },
                actor_label: :text,
                subject_label: :text
              },
              search: %w[ action actor_label subject_label outcome ],
              filters: { category: CATEGORIES },
              sorts: %w[ created_at ],
              default_sort: "created_at",
              default_dir: "desc"

    normalizes :actor_label, :subject_label, with: ->(value) { value&.truncate(255) }

    before_validation { self.category = action.to_s.split(".").first if category.blank? }

    validates :action, :category, presence: true
    validates :outcome, inclusion: { in: OUTCOMES }
    validates :source, inclusion: { in: SOURCES }, allow_nil: true

    def readonly? = persisted? || super
  end

  class_methods do
    def purge_expired(batch_size: PURGE_BATCH_SIZE)
      where(created_at: ...RETENTION.ago).in_batches(of: batch_size).delete_all
    end
  end
end
