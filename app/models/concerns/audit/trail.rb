# Uma linha por ação auditada, igual nas duas persistências. Só acréscimo: uma linha gravada nunca
# é editada nem apagada, só expira por idade (`purge_expired`). Os rótulos de ator e de registro
# auditado (`auditable_*`) são cópia do momento: o histórico sobrevive à exclusão de quem agiu e
# do registro.
module Audit::Trail
  extend ActiveSupport::Concern

  OUTCOMES = %w[ success failure denied ].freeze
  SOURCES = %w[ web api job system ].freeze
  # Categoria => ações conhecidas (`categoria.ação`). Cada fatia acrescenta as suas; daqui saem os
  # filtros e os rótulos da listagem.
  ACTIONS = {
    "user" => %w[ created updated destroyed ],
    "group" => %w[ created updated destroyed members_changed roles_changed ],
    "role" => %w[ created updated destroyed permissions_replaced ],
    "organization" => %w[ created updated status_changed plan_changed destroyed ]
  }.freeze
  CATEGORIES = ACTIONS.keys.freeze
  ACTION_NAMES = ACTIONS.flat_map { |category, names| names.map { |name| "#{category}.#{name}" } }.freeze
  RETENTION = 365.days
  PURGE_BATCH_SIZE = 1000

  included do
    include Formable::Presentable
    include Formable::Queryable

    shown_by :created_at, :outcome, :action, :actor_label, :auditable_label, :source, :ip_address, :request_id

    listed_by columns: %w[ created_at outcome action actor_label auditable_label ],
              types: {
                created_at: :datetime,
                outcome: { kind: :enumeration, values: OUTCOMES, colors: { success: "success", failure: "error", denied: "warning" } },
                action: { kind: :enumeration, values: ACTION_NAMES },
                actor_label: :text,
                auditable_label: :text
              },
              search: %w[ action actor_label auditable_label outcome ],
              filters: { category: CATEGORIES },
              sorts: %w[ created_at ],
              default_sort: "created_at",
              default_dir: "desc"

    normalizes :actor_label, :auditable_label, with: ->(value) { value&.truncate(255) }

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
