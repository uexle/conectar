require "test_helper"

class ApplicationMailerTest < ActionMailer::TestCase
  RESET_URL = "http://conectar.localhost/password/secret-token-123/edit"

  class RefusedDelivery
    def initialize(*)
    end

    def deliver!(_mail)
      raise "550 rejected one@example.com"
    end
  end

  teardown { destroy_tenant "mailerb", "mailera" }

  test "records a sent delivery on the control plane without tenant" do
    Tenancy::Record.without_tenant do
      assert_difference -> { Platform::MailDelivery.count }, 1 do
        PasswordsMailer.reset(platform_users(:one), RESET_URL).deliver_now
      end

      delivery = Platform::MailDelivery.last
      assert_equal "PasswordsMailer#reset", delivery.mailer
      assert_equal "Reset your password", delivery.subject
      assert_equal "one@example.com", delivery.to_address
      assert_equal "sent", delivery.status
      assert_nil delivery.error_class
      assert_nil delivery.error_message
      assert delivery.message_id.present?
    end
  end

  test "never persists the body, the link or the token" do
    Tenancy::Record.without_tenant do
      PasswordsMailer.reset(platform_users(:one), RESET_URL).deliver_now

      delivery = Platform::MailDelivery.last
      stored = delivery.attributes.values.join(" ")
      assert_no_match "secret-token-123", stored
      assert_no_match "password/", stored
      assert_no_match "You can reset your password", stored
      assert_equal %w[ created_at error_class error_message id mailer message_id request_id status subject to_address ],
        Platform::MailDelivery.column_names.sort
      assert_equal Platform::MailDelivery.column_names.sort, tenant_column_names(Organizations::MailDelivery).sort
    end
  end

  test "records a failed delivery and re-raises the original error" do
    Tenancy::Record.without_tenant do
      with_delivery_method(RefusedDelivery) do
        error = assert_raises(RuntimeError) do
          PasswordsMailer.reset(platform_users(:one), RESET_URL).deliver_now
        end
        assert_equal "550 rejected one@example.com", error.message
      end

      delivery = Platform::MailDelivery.last
      assert_equal "failed", delivery.status
      assert_equal "RuntimeError", delivery.error_class
      assert_equal "550 rejected [email]", delivery.error_message
      assert_equal "one@example.com", delivery.to_address
    end
  end

  test "a failed write is reported and neither blocks the delivery nor hides the error" do
    Tenancy::Record.without_tenant do
      with_failing_write do
        assert_error_reported(ActiveRecord::StatementInvalid) do
          assert_emails 1 do
            PasswordsMailer.reset(platform_users(:one), RESET_URL).deliver_now
          end
        end

        with_delivery_method(RefusedDelivery) do
          error = nil
          assert_error_reported(ActiveRecord::StatementInvalid) do
            error = assert_raises(RuntimeError) do
              PasswordsMailer.reset(platform_users(:one), RESET_URL).deliver_now
            end
          end
          assert_equal "550 rejected one@example.com", error.message
        end
      end
    end
  end

  test "writes to the tenant database of the delivery, never to another one or the control plane" do
    Tenancy::Record.create_tenant("mailera")
    Tenancy::Record.create_tenant("mailerb")

    assert_no_difference -> { Platform::MailDelivery.count } do
      Tenancy::Record.with_tenant("mailera") do
        PasswordsMailer.reset(platform_users(:one), RESET_URL).deliver_now
      end
    end

    assert_equal [ "one@example.com" ], Tenancy::Record.with_tenant("mailera") { Organizations::MailDelivery.pluck(:to_address) }
    assert_empty Tenancy::Record.with_tenant("mailerb") { Organizations::MailDelivery.all.to_a }
  end

  test "a failed delivery inside a tenant is recorded in that tenant" do
    Tenancy::Record.create_tenant("mailera")

    with_delivery_method(RefusedDelivery) do
      assert_raises(RuntimeError) do
        Tenancy::Record.with_tenant("mailera") { PasswordsMailer.reset(platform_users(:one), RESET_URL).deliver_now }
      end
    end

    assert_equal [ "failed" ], Tenancy::Record.with_tenant("mailera") { Organizations::MailDelivery.pluck(:status) }
    assert_equal 0, Platform::MailDelivery.count
  end

  test "deliver_later enqueued in a tenant is recorded by the job in that tenant" do
    Tenancy::Record.create_tenant("mailera")
    Tenancy::Record.create_tenant("mailerb")

    Tenancy::Record.with_tenant("mailera") do
      PasswordsMailer.reset(platform_users(:one), RESET_URL).deliver_later
    end
    assert_no_difference -> { Platform::MailDelivery.count } do
      perform_enqueued_jobs
    end

    assert_equal 1, Tenancy::Record.with_tenant("mailera") { Organizations::MailDelivery.count }
    assert_equal 0, Tenancy::Record.with_tenant("mailerb") { Organizations::MailDelivery.count }
  end

  test "deliver_later without tenant is recorded on the control plane" do
    Tenancy::Record.without_tenant do
      PasswordsMailer.reset(platform_users(:one), RESET_URL).deliver_later

      assert_difference -> { Platform::MailDelivery.count }, 1 do
        perform_enqueued_jobs
      end
    end
  end

  test "keeps the request id of the request that enqueued the mail" do
    Tenancy::Record.without_tenant do
      Current.request_id = "req-123"
      PasswordsMailer.reset(platform_users(:one), RESET_URL).deliver_later
      Current.reset
      perform_enqueued_jobs

      assert_equal "req-123", Platform::MailDelivery.last.request_id
    end
  end

  test "is configured in development and test without credentials" do
    assert_predicate ApplicationMailer, :configured?
    assert_equal ApplicationMailer::DEVELOPMENT_FROM, ApplicationMailer.sender
  end

  test "production needs smtp address and from" do
    with_production(address: "smtp.example.com", from: "conectar <no-reply@example.com>") do
      assert_predicate ApplicationMailer, :configured?
      assert_equal "conectar <no-reply@example.com>", ApplicationMailer.sender
    end
  end

  test "production without from is not configured and has no sender" do
    with_production(address: "smtp.example.com") do
      assert_not_predicate ApplicationMailer, :configured?
      assert_nil ApplicationMailer.sender
    end
  end

  test "production without address is not configured" do
    with_production(from: "conectar <no-reply@example.com>") do
      assert_not_predicate ApplicationMailer, :configured?
    end
  end

  test "production without smtp credentials is not configured" do
    with_production(nil) do
      assert_not_predicate ApplicationMailer, :configured?
    end
  end

  private
  def with_failing_write
    Platform::MailDelivery.define_singleton_method(:create!) { |*| raise ActiveRecord::StatementInvalid, "database is locked" }
    yield
  ensure
    Platform::MailDelivery.singleton_class.remove_method(:create!)
  end

  def with_delivery_method(klass)
    ActionMailer::Base.add_delivery_method :refused, klass
    previous = ActionMailer::Base.delivery_method
    ActionMailer::Base.delivery_method = :refused
    yield
  ensure
    ActionMailer::Base.delivery_method = previous
  end

  def with_production(smtp)
    credentials = Rails.application.credentials
    credentials.define_singleton_method(:smtp) { smtp }
    previous_env = Rails.env
    Rails.env = "production"
    yield
  ensure
    Rails.env = previous_env
    credentials.singleton_class.remove_method(:smtp)
  end
end
