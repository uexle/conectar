# Uma linha por ação auditada, igual em qualquer persistência. Só acréscimo: uma linha gravada
# nunca é editada nem apagada, só expira por idade (`purge_expired`). Os rótulos de ator e de
# registro auditado (`auditable_*`) são cópia do momento: o histórico sobrevive à exclusão de
# quem agiu e do registro.
#
# A classe que inclui o concern (a trilha) declara o que é só dela:
#
#   class Platform::AuditEvent < ApplicationRecord
#     include Audit::Trail
#
#     audit_catalog "user" => %w[ created updated destroyed ], "group" => %w[ created members_changed ]
#
#     def self.current_actor = Current.platform_user
#   end
#
# O catálogo (categoria => ações) alimenta validação, filtro e rótulos da listagem; uma ação fora
# dele não grava, então um model novo sem categoria falha no primeiro teste.
module Audit::Trail
  extend ActiveSupport::Concern

  OUTCOMES = %w[ success failure denied ].freeze
  SOURCES = %w[ web api job system ].freeze
  RETENTION = 365.days
  PURGE_BATCH_SIZE = 1000

  included do
    include Formable::Presentable
    include Formable::Queryable

    shown_by :created_at, :outcome, :action, :actor_label, :auditable_label, :source, :ip_address, :request_id

    normalizes :actor_label, :auditable_label, with: ->(value) { value&.truncate(255) }

    before_validation { self.category = action.to_s.split(".").first if category.blank? }

    validates :action, :category, presence: true
    validates :outcome, inclusion: { in: OUTCOMES }
    validates :source, inclusion: { in: SOURCES }, allow_nil: true

    def readonly? = persisted? || super

    # `destroy` already raises for a read-only row; `delete` skips that guard, so it is closed here.
    # The only way to remove events is `purge_expired`.
    def delete = persisted? ? raise(ActiveRecord::ReadOnlyRecord, "#{self.class.name} is append only") : super
  end

  class_methods do
    # Categoria => ações (`categoria.ação`). Declara o catálogo da trilha e configura a listagem.
    def audit_catalog(catalog)
      @audit_catalog = catalog.transform_values { |names| Array(names).freeze }.freeze
      action_names = @audit_catalog.flat_map { |category, names| names.map { |name| "#{category}.#{name}" } }.freeze

      validates :action, inclusion: { in: action_names }, if: -> { action.present? }
      listed_by columns: %w[ created_at outcome action actor_label auditable_label ],
                types: {
                  created_at: :datetime,
                  outcome: { kind: :enumeration, values: OUTCOMES, colors: { success: "success", failure: "error", denied: "warning" } },
                  action: { kind: :enumeration, values: action_names },
                  actor_label: :text,
                  auditable_label: :text
                },
                search: %w[ action actor_label auditable_label outcome ],
                filters: { category: @audit_catalog.keys },
                sorts: %w[ created_at ],
                default_sort: "created_at",
                default_dir: "desc"
    end

    # Quem age quando o chamador não diz: o usuário da superfície desta trilha (`Current.…`).
    def current_actor
      raise NotImplementedError, "#{name} must define .current_actor"
    end

    def purge_expired(batch_size: PURGE_BATCH_SIZE)
      where(created_at: ...RETENTION.ago).in_batches(of: batch_size).delete_all
    end
  end
end
