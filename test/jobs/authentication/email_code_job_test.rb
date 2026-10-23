require "test_helper"

class EmailCodeJobTest < ActiveJob::TestCase
  include MailTestHelper

  test "issues the code inside perform and mails it" do
    user = platform_users(:one)

    Authentication::EmailCodeJob.perform_now(Platform::User, user.email, :sign_in, "10.0.0.1", nonce: "n")

    assert_equal [ user.email ], ActionMailer::Base.deliveries.last.to
    assert_equal "10.0.0.1", Platform::EmailCode.last.ip_address
    assert Platform::EmailCode.verify(user, purpose: :sign_in, code: delivered_code, nonce: "n")
  end

  test "sends nothing when no account has that email" do
    assert_no_difference [ -> { ActionMailer::Base.deliveries.size }, -> { Platform::EmailCode.count } ] do
      Authentication::EmailCodeJob.perform_now(Platform::User, "nobody@example.com", :sign_in, "10.0.0.1", nonce: "n")
    end
  end

  test "a malformed address or a list of recipients is never mailed" do
    [ "#{platform_users(:one).email}, other@example.com", "x@example.com;y@example.com", "bad" ].each do |email|
      assert_no_difference [ -> { ActionMailer::Base.deliveries.size }, -> { Platform::EmailCode.count } ] do
        Authentication::EmailCodeJob.perform_now(Platform::User, email, :sign_up, "10.0.0.1", nonce: "n", payload: {})
      end
    end
  end

  test "stages a sign up code with its payload for an email without account" do
    payload = { "first_name" => "Ada", "last_name" => "Lovelace", "password_digest" => "digest" }

    Authentication::EmailCodeJob.perform_now(Platform::User, "new@example.com", :sign_up, "10.0.0.1", nonce: "n", payload:)

    record = Platform::EmailCode.last
    assert_nil record.user_id
    assert_equal payload, record.payload
    assert_equal [ "new@example.com" ], ActionMailer::Base.deliveries.last.to
  end

  test "a sign up code is not sent to an email that already has an account" do
    assert_no_difference -> { Platform::EmailCode.count } do
      Authentication::EmailCodeJob.perform_now(Platform::User, platform_users(:one).email, :sign_up, "10.0.0.1", nonce: "n")
    end
  end

  test "the code is never an argument of the enqueued job" do
    user = platform_users(:one)

    perform_enqueued_jobs do
      Authentication::EmailCodeJob.perform_later(Platform::User, user.email, :sign_in, "10.0.0.1", nonce: "n")
    end

    assert_no_match delivered_code, performed_jobs.map { |job| job[:args] }.inspect
  end

  test "a delivery failure is logged without the address" do
    original = AuthMailer.method(:code)
    AuthMailer.define_singleton_method(:code) { |*| raise "refused #{platform_users(:one).email}" }

    logs = capture_debug_logs { Authentication::EmailCodeJob.perform_now(Platform::User, platform_users(:one).email, :sign_in, "10.0.0.1") }

    assert_match "[mail] code delivery failed", logs
    assert_no_match platform_users(:one).email, logs
  ensure
    AuthMailer.define_singleton_method(:code, original)
  end
end
