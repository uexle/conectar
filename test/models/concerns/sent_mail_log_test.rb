require "test_helper"

class SentMailLogTest < ActiveSupport::TestCase
  test "accepts only sent and failed" do
    assert build_delivery(status: "sent").valid?
    assert build_delivery(status: "failed").valid?
    assert_not build_delivery(status: "bounced").valid?
    assert_not build_delivery(mailer: nil).valid?
  end

  test "truncates the error message and the free text columns" do
    delivery = build_delivery(error_message: "x" * 900, subject: "s" * 400, to_address: "a" * 400)

    assert_equal 500, delivery.error_message.length
    assert_equal 255, delivery.subject.length
    assert_equal 255, delivery.to_address.length
  end

  test "masks addresses quoted in the error message" do
    delivery = build_delivery(error_message: "550 rejected ana@example.com for <bob@example.com>")

    assert_equal "550 rejected [email] for <[email]>", delivery.error_message
  end

  test "is append-only" do
    delivery = build_delivery.tap(&:save!)

    assert delivery.readonly?
    assert_raises(ActiveRecord::ReadOnlyRecord) { delivery.update!(status: "failed") }
    assert_raises(ActiveRecord::ReadOnlyRecord) { delivery.destroy }
    assert_raises(ActiveRecord::ReadOnlyRecord) { delivery.update_column(:status, "failed") }
    assert_equal "sent", delivery.reload.status
  end

  test "has no column for the body, headers, link or code" do
    forbidden = %w[ body html text content headers url link token code ]

    assert_empty Platform::MailDelivery.column_names & forbidden
    assert_empty tenant_column_names(Organizations::MailDelivery) & forbidden
  end

  test "purge_expired removes only records past the retention in batches" do
    old = build_delivery.tap(&:save!)
    boundary = build_delivery.tap(&:save!)
    fresh = build_delivery.tap(&:save!)
    old.class.where(id: old.id).update_all(created_at: (SentMailLog::RETENTION + 1.day).ago)
    old.class.where(id: boundary.id).update_all(created_at: (SentMailLog::RETENTION - 1.hour).ago)

    assert_equal 90.days, SentMailLog::RETENTION
    assert_equal 1, Platform::MailDelivery.purge_expired(batch_size: 1)
    assert_equal [ boundary.id, fresh.id ].sort, Platform::MailDelivery.pluck(:id).sort
  end

  test "lists newest first and searches recipient, subject and mailer" do
    older = build_delivery(to_address: "ana@example.com", subject: "Welcome", mailer: "UsersMailer#welcome").tap(&:save!)
    newer = build_delivery(to_address: "bob@example.com", subject: "Reset", mailer: "PasswordsMailer#reset", status: "failed").tap(&:save!)
    Platform::MailDelivery.where(id: older.id).update_all(created_at: 2.days.ago)

    assert_equal [ newer.id, older.id ], Platform::MailDelivery.listing.pluck(:id)
    assert_equal [ older.id ], Platform::MailDelivery.listing(q: "ana@").pluck(:id)
    assert_equal [ older.id ], Platform::MailDelivery.listing(q: "Welcome").pluck(:id)
    assert_equal [ newer.id ], Platform::MailDelivery.listing(q: "PasswordsMailer").pluck(:id)
    assert_equal [ newer.id ], Platform::MailDelivery.listing(filter: "failed").pluck(:id)
  end

  test "breaks ties on the same instant from the newest to the oldest" do
    moment = Time.current.change(usec: 0)
    first, second, third = 3.times.map { build_delivery.tap { |delivery| delivery.created_at = moment }.tap(&:save!) }

    assert_equal [ third.id, second.id, first.id ], Platform::MailDelivery.listing.pluck(:id)
  end

  private
  def build_delivery(**overrides)
    Platform::MailDelivery.new({
      mailer: "PasswordsMailer#reset",
      subject: "Reset your password",
      to_address: "one@example.com",
      status: "sent"
    }.merge(overrides))
  end
end
