# One row per mail the app tried to send — metadata only. The body, headers,
# links and codes are credentials and are never stored here. `sent` means the
# SMTP server accepted the message, not that it reached the inbox.
#
# Included by Platform::MailDelivery and Organizations::MailDelivery: same
# shape, one per persistence.
module SentMailLog
  extend ActiveSupport::Concern

  STATUSES = %w[ sent failed ].freeze
  RETENTION = 90.days
  PURGE_BATCH_SIZE = 1000
  EMAIL = /[^\s<>"',;]+@[^\s<>"',;]+/

  # SMTP errors and job logs may quote the recipient: every place that records or logs one masks it.
  def self.mask_emails(text) = text.to_s.gsub(EMAIL, "[email]")

  included do
    include Formable::Presentable
    include Formable::Queryable

    shown_by :created_at, :status, :to_address, :subject, :mailer, :error_class, :error_message, :message_id, :request_id

    listed_by columns: %w[created_at status to_address subject mailer],
              types: {
                created_at: :datetime,
                status: { kind: :enumeration, values: STATUSES, colors: { sent: "success", failed: "error" } },
                to_address: :text,
                subject: :text,
                mailer: :text
              },
              search: %w[to_address subject mailer],
              filters: { status: STATUSES },
              sorts: %w[created_at],
              default_sort: "created_at",
              default_dir: "desc"

    # The SMTP error may quote the recipient; the address already has its own column.
    normalizes :error_message, with: ->(message) { SentMailLog.mask_emails(message).truncate(500) }
    normalizes :subject, :to_address, with: ->(value) { value.truncate(255) }

    validates :mailer, presence: true
    validates :status, inclusion: { in: STATUSES }

    # Append-only: a saved row is never edited or destroyed, only purged by age.
    def readonly? = persisted? || super
  end

  class_methods do
    def purge_expired(batch_size: PURGE_BATCH_SIZE)
      where(created_at: ...RETENTION.ago).in_batches(of: batch_size).delete_all
    end
  end
end
