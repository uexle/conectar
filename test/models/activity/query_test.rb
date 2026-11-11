require "test_helper"

class Activity::QueryTest < ActiveSupport::TestCase
  test "combines audit category and outcome and searches the recorded labels" do
    matching = Platform::AuditEvent.create!(action: "user.updated", outcome: "failure", actor_label: "Ana", auditable_label: "Reader")
    Platform::AuditEvent.create!(action: "user.created", actor_label: "Ana")
    Platform::AuditEvent.create!(action: "group.updated", outcome: "failure", actor_label: "Ana")

    assert_equal [ matching.id ], audit(q: "Ana", category: [ "user" ], outcome: [ "failure" ]).pluck(:id)
    assert_equal [ matching.id ], audit(q: "Reader").pluck(:id)
    assert_equal [ matching.id ], audit(q: "failure", category: [ "user" ]).pluck(:id)
    assert_equal 3, audit(category: [ "invalid" ], outcome: [ "invalid" ]).count
  end

  test "searches all email metadata and filters the delivery outcome" do
    first = delivery(to_address: "ana@example.com", subject: "Welcome", mailer: "WelcomeMailer#hello")
    second = delivery(status: "failed", subject: "Reset", mailer: "PasswordsMailer#reset")

    assert_equal [ first.id ], emails(q: "ana@").pluck(:id)
    assert_equal [ first.id ], emails(q: "Welcome").pluck(:id)
    assert_equal [ second.id ], emails(q: "PasswordsMailer", status: [ "failed" ]).pluck(:id)
    assert_empty emails(q: "PasswordsMailer", status: [ "sent" ])
  end

  test "treats wildcard characters literally and breaks chronological ties by id" do
    moment = Time.current.change(usec: 0)
    first = delivery(subject: "100%_done", created_at: moment)
    second = delivery(subject: "100 percent", created_at: moment)

    assert_equal [ second.id, first.id ], emails.pluck(:id)
    assert_equal [ first.id ], emails(q: "%_").pluck(:id)
    assert_empty emails(q: "' OR 1=1 --")
  end

  private

  def audit(**query) = Activity::Query.new(Platform::AuditEvent, kind: :audit, query:).records
  def emails(**query) = Activity::Query.new(Platform::MailDelivery, kind: :emails, query:).records
  def delivery(**attributes) = Platform::MailDelivery.create!({ mailer: "Mailer#send", to_address: "one@example.com", status: "sent" }.merge(attributes))
end
