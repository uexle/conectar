require "test_helper"

class MailerTest < ActiveSupport::TestCase
  test "is configured in development and test without credentials" do
    assert_predicate Mailer, :configured?
    assert_equal Mailer::DEVELOPMENT_FROM, Mailer.from
  end

  test "production needs smtp address and from" do
    with_production(address: "smtp.example.com", from: "conectar <no-reply@example.com>") do
      assert_predicate Mailer, :configured?
      assert_equal "conectar <no-reply@example.com>", Mailer.from
    end
  end

  test "production without from is not configured and has no sender" do
    with_production(address: "smtp.example.com") do
      assert_not_predicate Mailer, :configured?
      assert_nil Mailer.from
    end
  end

  test "production without address is not configured" do
    with_production(from: "conectar <no-reply@example.com>") do
      assert_not_predicate Mailer, :configured?
    end
  end

  test "production without smtp credentials is not configured" do
    with_production(nil) do
      assert_not_predicate Mailer, :configured?
    end
  end

  private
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
